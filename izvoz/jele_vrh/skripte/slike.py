# Providne slike 4 jele za interfejs: bv/bin/python slike.py -- <blend> <izlaz> <Biom>
import bpy, sys, math
from mathutils import Vector
BL, OD, B = sys.argv[sys.argv.index("--")+1:]
bpy.ops.wm.open_mainfile(filepath=BL); sc = bpy.context.scene
GL = {'Sever':(60,200,255),'Istok':(255,140,30),'Jug':(130,230,60),'Zapad':(190,95,255)}   # kao jele_biom/napravi_slike.py
sc.render.engine='CYCLES'; sc.cycles.samples=32; sc.cycles.use_denoising=True; sc.render.film_transparent=True
sc.render.resolution_x=sc.render.resolution_y=1024; sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA'; sc.view_settings.view_transform='Standard'
w=bpy.data.worlds.new('W'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.62,.68,.76,1); w.node_tree.nodes['Background'].inputs[1].default_value=1.0
sun=bpy.data.lights.new('s','SUN'); sun.energy=3.4; so=bpy.data.objects.new('s',sun); sc.collection.objects.link(so); so.rotation_euler=(math.radians(50),0,math.radians(35))
g=[o for o in sc.objects if o.type=='MESH' and o.name.startswith(f'Jela_{B}_')]
for o in sc.objects:
    if o.type=='MESH': o.hide_render=o not in g
b=bpy.data.materials['Sjaj_'+B].node_tree.nodes['Principled BSDF']; b.inputs['Emission Color'].default_value=(*[(x/255)**2.2 for x in GL[B]],1); b.inputs['Emission Strength'].default_value=1; b.inputs['Roughness'].default_value=1; b.inputs['Specular IOR Level'].default_value=0
P=[o.matrix_world@Vector(c) for o in g for c in o.bound_box]; mn=[min(p[i] for p in P) for i in range(3)]; mx=[max(p[i] for p in P) for i in range(3)]
c=Vector([(x+y)/2 for x,y in zip(mn,mx)]); H=mx[2]-mn[2]
cam=bpy.data.cameras.new('c'); cam.lens=50; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; d=H*1.75
co.location=c+Vector((d*.62,-d*.78,H*.12+d*.1)); co.rotation_euler=(c-co.location).to_track_quat('-Z','Y').to_euler()
sc.render.filepath=f'{OD}/r_{B}.png'; bpy.ops.render.render(write_still=True)
