@testable import Apex
import RacingCore
import simd

/// Include landscape geometry. Counting only the roof misses the trackside
/// barriers and makes moving a static asset to instances look like a cost.
@main struct IndoorGeometry {
    static func main() {
        let course = Course(track:Circuit(.hindmarsh),.electric,versus:.electric,previewOnly:true)
        print("station,camera,vertexBytes,instanceBytes,submittedTriangles,instanceDraws,instances")
        for station: Float in [-10,12,55,112,167,215] {
            for camera: Camera in [Camera.driver,.map] {
                let scene = Scene(course:course,pose:course.lap.pose(at:station),camera:camera,
                                  guide:false,compare:false,motion:course.lap.motion(at:station))
                let frame = scene.frame(16/9)
                let eye = P(frame.eye.x,frame.eye.y,frame.eye.z)
                let planes = RenderVisibility.cameraPlanes(frame)
                var bytes = 0, placements = 0, tris = 0, calls = 0, instances = 0
                for mesh in scene.staticMeshes {
                    bytes += mesh.vertices.count*MemoryLayout<Vertex>.stride
                    if let batch = mesh.instances {
                        let n = batch.visible(planes,eye:eye).count
                        let capacity = 4096/MemoryLayout<HallPose>.stride
                        placements += batch.poses.count*MemoryLayout<HallPose>.stride
                        calls += (n+capacity-1)/capacity
                        instances += n
                        tris += n*mesh.vertices.count/3
                    } else if mesh === course.landscape || mesh === course.roof {
                        tris += RenderVisibility(mesh).visible(planes).reduce(0) { $0+$1.count/3 }
                    } else {
                        tris += mesh.vertices.count/3
                    }
                }
                print("\(station),\(camera),\(bytes),\(placements),\(tris),\(calls),\(instances)")
            }
        }
    }
}
