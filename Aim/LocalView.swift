import CoreImage
import Foundation
import simd

// One pinhole view of the stable source frame, for a local crop only. Camera axes
// match ShotPlan: +X right, +Y up, rear camera along -Z. Image coordinates are top-down.
struct LocalView {
    let framing: Framing
    let sourcePose, pose: simd_quatd
    private let relative: simd_quatd // target camera to source camera
    private let worldUp: SIMD3<Double>
    private let sourceSpan, span, aspect: Double
    let sourceCorners: [CGPoint] // top left, top right, bottom right, bottom left

    struct Record:Codable {
        let sourceCorners:[CGPoint], sourcePose:[Double], targetPose:[Double]
        let sourceSpan, aspect:Double
    }
    var record:Record {
        func values(_ q:simd_quatd)->[Double] {[q.imag.x,q.imag.y,q.imag.z,q.real]}
        return .init(sourceCorners:sourceCorners,sourcePose:values(sourcePose),targetPose:values(pose),sourceSpan:sourceSpan,aspect:aspect)
    }

    init?(_ proposed: Framing, scout: Scout) {
        guard let q=scout.pose, Self.valid(q), let gravity=scout.gravity,
              simd_length(gravity).isFinite,simd_length(gravity)>0,
              scout.span.isFinite,scout.span>0,scout.aspect.isFinite,scout.aspect>0 else {return nil}
        let r=proposed.rect, s=Double(scout.span), a=Double(scout.aspect)
        guard Framing.full.rect.contains(r),r.width>=0.4,abs(r.width-r.height)<1e-10 else {return nil}
        let forward=simd_normalize(Self.ray(CGPoint(x:r.midX,y:r.midY),span:s,aspect:a))
        let up = -simd_normalize(gravity), horizontal=simd_cross(forward,up)
        // Near a vertical optical axis gravity cannot establish a reliable horizon.
        guard simd_length(horizontal)>=CameraAngles.minimumHorizontal else {return nil}
        let right=simd_normalize(horizontal), top=simd_cross(right,forward)
        let rotation=simd_quatd(simd_double3x3(columns:(right,top,-forward))).normalized

        // Intersect the four corner rays with every source-frustum half space.
        // At fixed aim, their minimum clearance is room - targetSpan * spread.
        var targetSpan=s*Double(r.width)
        for normal in [SIMD3(1,0,-s*a),SIMD3(-1,0,-s*a),SIMD3(0,1,-s),SIMD3(0,-1,-s)] {
            let room=simd_dot(normal,forward)
            let spread=a*abs(simd_dot(normal,right))+abs(simd_dot(normal,top))
            if spread>0 {targetSpan=min(targetSpan,room/spread)}
        }
        let side=CGFloat(targetSpan/s)
        guard side>=0.4-1e-12 else {return nil}
        let fit:Framing
        if r.width-side>1e-12 {
            fit=Framing(title:proposed.title=="原景" ? "调平取景":proposed.title,
                        rect:GuideFrames.centered(CGPoint(x:r.midX,y:r.midY),CGSize(width:max(0.4,side),height:max(0.4,side))))
        } else {fit=proposed}
        framing=fit; sourceSpan=s; span=s*Double(fit.rect.width); aspect=a
        sourcePose=q.normalized; relative=rotation; pose=(q.normalized*rotation).normalized
        worldUp=q.normalized.act(up)
        guard let corners=Self.corners(rotation,source:s,target:span,aspect:a) else {return nil}
        sourceCorners=corners
    }
    private static func valid(_ q:simd_quatd)->Bool {
        let n=simd_length(q.vector);return n.isFinite && n>0
    }
    private static func ray(_ p:CGPoint,span:Double,aspect:Double)->SIMD3<Double> {
        SIMD3((2*Double(p.x)-1)*span*aspect,(1-2*Double(p.y))*span,-1)
    }
    private static func pixel(_ r:SIMD3<Double>,span:Double,aspect:Double)->CGPoint? {
        guard r.z < -1e-10 else {return nil}
        return CGPoint(x:0.5-r.x/(2*r.z*span*aspect),y:0.5+r.y/(2*r.z*span))
    }
    private static let unitCorners=[CGPoint.zero,CGPoint(x:1,y:0),CGPoint(x:1,y:1),CGPoint(x:0,y:1)]
    private static func corners(_ rotation:simd_quatd,source:Double,target:Double,aspect:Double)->[CGPoint]? {
        var result=[CGPoint]()
        for p in unitCorners {
            guard let v=pixel(rotation.act(ray(p,span:target,aspect:aspect)),span:source,aspect:aspect),
                  v.x >= -1e-10,v.y >= -1e-10,v.x<=1+1e-10,v.y<=1+1e-10 else {return nil}
            result.append(CGPoint(x:min(1,max(0,v.x)),y:min(1,max(0,v.y))))
        }
        return result
    }
    func project(_ p:CGPoint,at live:simd_quatd? = nil)->CGPoint? {
        let rotation=live.map{$0.inverse*sourcePose} ?? relative.inverse
        return Self.pixel(rotation.act(Self.ray(p,span:sourceSpan,aspect:aspect)),span:span,aspect:aspect)
    }
    func sourceCenter(at live:simd_quatd)->CGPoint? {
        Self.pixel((sourcePose.inverse*live).act(SIMD3(0,0,-1)),span:sourceSpan,aspect:aspect)
    }
    func project(_ box:CGRect,at live:simd_quatd? = nil)->CGRect? {
        var rect=CGRect.null
        for c in Self.unitCorners {
            guard let p=project(CGPoint(x:box.minX+c.x*box.width,y:box.minY+c.y*box.height),at:live) else {return nil}
            rect=rect.union(CGRect(origin:p,size:.zero))
        }
        return rect
    }
    func contains(_ box:CGRect)->Bool {
        guard let b=project(box) else {return false}
        return Framing.full.rect.insetBy(dx:-1e-9,dy:-1e-9).contains(b)
    }
    // The same four rays used to project anchor coordinates supply Core Image's
    // source quadrilateral. No affine approximation, blank borders or extrapolation.
    func render(_ image:CIImage,using ci:CIContext,at live:simd_quatd? = nil)->CGImage? {
        let quad:[CGPoint]
        if let live {
            guard Self.valid(live),let points=Self.corners(sourcePose.inverse*live.normalized,source:sourceSpan,target:span,aspect:aspect) else {return nil}
            quad=points
        } else {quad=sourceCorners}
        let e=image.extent
        func ciPoint(_ p:CGPoint)->CIVector {CIVector(x:e.minX+p.x*e.width,y:e.maxY-p.y*e.height)}
        let corrected=image.applyingFilter("CIPerspectiveCorrection",parameters:[
            "inputTopLeft":ciPoint(quad[0]),"inputTopRight":ciPoint(quad[1]),
            "inputBottomRight":ciPoint(quad[2]),"inputBottomLeft":ciPoint(quad[3]),"inputCrop":true])
        let from=corrected.extent
        guard !from.isEmpty,!from.isInfinite,from.width.isFinite,from.height.isFinite else {return nil}
        let out=CGRect(x:0,y:0,width:max(1,(e.width*framing.rect.width).rounded()),
                       height:max(1,(e.height*framing.rect.height).rounded()))
        let normalized=corrected.transformed(by:CGAffineTransform(translationX:-from.minX,y:-from.minY))
            .transformed(by:CGAffineTransform(scaleX:out.width/from.width,y:out.height/from.height))
        return ci.createCGImage(normalized,from:out)
    }

    struct PoseError:Codable {
        let x,y,rollDegrees:Double // planned center in the live image, relative to its center
        var suggestion:Suggestion? {
            if max(abs(x),abs(y))>VisualMatch.positionTolerance {
                return abs(x)>=abs(y) ? Suggestion(action:"pan",direction:x>0 ? "right":"left")
                                       : Suggestion(action:"tilt",direction:y>0 ? "down":"up")
            }
            if abs(rollDegrees)>LocalView.rollTolerance {
                return Suggestion(action:"roll",direction:rollDegrees>0 ? "counterclockwise":"clockwise")
            }
            return nil
        }
    }
    static let rollTolerance=3.0
    func error(at live:simd_quatd?) -> PoseError? {
        guard let live,Self.valid(live) else {return nil}
        let inverse=live.normalized.inverse
        let up=inverse.act(worldUp)
        guard hypot(up.x,up.y)>=CameraAngles.minimumHorizontal,
              let p=Self.pixel(inverse.act(pose.act(SIMD3(0,0,-1))),span:span,aspect:aspect) else {return nil}
        return .init(x:Double(p.x)-0.5,y:Double(p.y)-0.5,rollDegrees:atan2(-up.x,up.y)*180/Double.pi)
    }
}
