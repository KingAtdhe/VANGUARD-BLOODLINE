# D-159: the rest direction of the face of a fighter model, from the mirror symmetry of the head.
# Run with Blender's Python: python3 tools/blender/face_rest_yaw.py (reads the installed kairo.glb).
import bpy, numpy as np
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='/home/claude/vanguard-bloodline/assets/characters/kairo/kairo.glb')
ob=max([o for o in bpy.data.objects if o.type=='MESH'],key=lambda o:len(o.data.vertices))
co=np.array([ (ob.matrix_world@v.co)[:] for v in ob.data.vertices])
# Blender z up, model faces -Y
for lo,hi in ((1.60,1.72),(1.62,1.70)):
    m=(co[:,2]>lo)&(co[:,2]<hi)&(np.abs(co[:,0])<0.15)
    h=co[m]
    # find the face direction: the direction in xy maximizing extent asymmetry -> use the horizontal slice convex shape: farthest point from centroid
    c=h[:,:2].mean(0)
    best=None
    for ang in np.arange(-60,61,1):
        a=np.radians(ang); d=np.array([np.sin(a),-np.cos(a)])   # yaw ang from -Y toward +X
        # mirror symmetry score: reflect points across the line through c along d
        p=h[:,:2]-c
        n=np.array([d[1],-d[0]])
        refl=p-2*np.outer(p@n,n)
        # nearest-neighbour distance of reflected points to the set
        from scipy.spatial import cKDTree
        t=cKDTree(p); dist,_=t.query(refl)
        s=dist.mean()
        if best is None or s<best[0]: best=(s,ang)
    print('slice',lo,hi,'n',m.sum(),'symmetry axis yaw (deg from -Y toward +X):',best[1],'score',round(best[0],4))
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
for b in ('LeftUpperArm','RightUpperArm','LeftUpperLeg','RightUpperLeg','Head','Neck'):
    print(b, tuple(round(x,3) for x in (arm.matrix_world@arm.data.bones[b].head_local)))
