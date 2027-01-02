# 4 jele (jedna po biomu) sa vrhom: Sever glava Listenera, Istok fenjer, Jug sekira, Zapad duh (2.1.2027, umesto kaputa).
# bvenv/bin/python vrh4.py -- <T2_jele/v5> <izlaz>     (u istom folderu: jele_runda2.py, jele_v5.py)
import os, sys
D = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(D, "jele_runda2.py")).read(); src = src[:src.rindex("\nmain()")]
__file__ = os.path.join(D, "jele_runda2.py"); exec(compile(src, __file__, "exec"))
BOJE = dict(Sever=(45, 165, 255), Istok=(250, 100, 10), Jug=(80, 205, 30), Zapad=(145, 60, 245))   # KonfigFX.BOJA_NEONA
PAR = dict(Sever="Listener", Istok="Seeker", Jug="Axe", Zapad="Ghost")

def ploca(m, pts, d, b):
    """ravna ploca u ravni SD-Z od konture (suprotno od kazaljke, gledano sa FW), debljine po tacki d"""
    n = len(pts); P = lambda k, sg: SD*pts[k][0]+Zv*pts[k][1]+FW*sg*pts[k][2]*d
    c = [sum(p[i] for p in pts)/n for i in (0, 1)]; C = SD*c[0]+Zv*c[1]
    def lice(f, smer):
        if (f[1]-f[0]).cross(f[2]-f[0]).dot(smer) < 0: f.reverse()
        m.face(f, [J.cu(b, "glatko", *u) for u in ((0, 0), (1, 0), (1, 1), (0, 1))[:len(f)]])
    for k in range(n):
        j = (k+1) % n
        for sg in (-1, 1): lice([P(k, sg), P(j, sg), C+FW*sg*d], FW*sg)
        q = P(k, 1)+P(j, 1)+P(k, -1)+P(j, -1); lice([P(k, 1), P(j, 1), P(j, -1), P(k, -1)], q/4-C)

def vrh_axe(U, S, s):
    """sekira zabodena drskom u vrh: siroka celicna glava, usijana ostrica, smola curi"""
    zg = s*1.66
    stap(U, Zv*-s*0.15, Zv*s*0.75, s*0.24, "kora_tamna"); stap(U, Zv*s*0.7, Zv*(zg+s*0.66), s*0.2, "kora_tamna")
    for z in (0.35, 0.62): kocka(U, Zv*s*z, RF, (s*0.3, s*0.3, s*0.1), "crna", gl=True)                 # omotana koza
    for z in (0.1, 1.05): stap(S, Zv*s*z+FW*s*0.13-SD*s*0.05, Zv*s*(z+0.2)+FW*s*0.13+SD*s*0.05, s*0.07, "bela")   # pukotine na drsci
    kocka(U, Zv*zg, RF, (s*0.44, s*0.5, s*0.74), "crna", gl=True)                                       # usica
    G = 1.35; L = lambda pts: [(x*s*G, zg+z*s*G, q) for x, z, q in pts]
    ploca(U, L([(0.15, 0.24, 1), (0.15, -0.24, 1), (0.5, -0.36, .9), (0.78, -0.62, .7), (0.9, 0, .7), (0.78, 0.52, .7), (0.5, 0.3, .9)]), s*0.13, "celik")
    ploca(S, L([(0.74, -0.64, 1), (0.8, -0.8, .3), (1.04, -0.44, .3), (1.14, -0.04, .3), (1.04, 0.38, .3), (0.8, 0.72, .3), (0.74, 0.54, 1), (0.87, 0, 1)]), s*0.11, "bela")
    ploca(U, L([(-0.15, 0.22, 1), (-0.48, 0.28, 1), (-0.48, -0.28, 1), (-0.15, -0.22, 1)]), s*0.17, "celik")  # tupi kraj
    for x, l in ((0.84, 0.34), (0.98, 0.2)):                                                              # smola curi sa ostrice
        z0 = zg-s*G*(0.66 if x < .9 else 0.46); p = SD*s*G*x+Zv*z0
        valjak(S, p-Zv*s*l/2, rot(0, math.pi, 0), s*0.07, s*l, "bela", n=5, r2=s*0.02, kape=False); kugla(S, p-Zv*s*l, s*0.085, "bela", nl=3, nm=5, sz=1.4)
    return zg+s*0.98
VRHOVI["Axe"] = vrh_axe

def vrh_duh(U, S, s):
    """veliki duh koji izlazi iz vrha: uvijen rep, podignute ruke, crne oci i razjapljena usta"""
    def cev(m, T, n, b="bela"):   # cev kroz prstenove (sredina, poluprecnik levo-desno, napred-nazad), kraj u siljak
        q = lambda t, j: t[0]+SD*math.cos(2*math.pi*j/n)*t[1]+FW*math.sin(2*math.pi*j/n)*t[2]
        for a, c in zip(T, T[1:]):
            for k in range(n):
                f = [q(a, k), q(a, k+1), q(c, k+1), q(c, k)]; o = (a[0]+c[0])/2; no = (f[2]-f[0]).cross(f[3]-f[1])
                if no.dot(sum(f, Vector())/4-o) < 0: f.reverse()
                m.face(f, [J.cu(b, "glatko", *u) for u in ((0, 0), (1, 0), (1, 1), (0, 1))], True)
    P = lambda x, z, y=0: (SD*x+Zv*z+FW*y)*s
    cev(S, [(P(x, z), r*s, r*.86*s) for x, z, r in ((0, -.1, .1), (.2, .12, .15), (.3, .34, .22), (.16, .56, .33), (.02, .8, .45), (0, 1.1, .54), (0, 1.42, .57), (0, 1.7, .5), (0, 1.9, .34), (0, 2.0, .14), (0, 2.03, .01))], 12)
    for sg in (-1, 1):
        R = [(.36, .98, .2), (.66, 1.02, .17), (.86, 1.24, .14), (.96, 1.5, .15)]                       # podignuta ruka
        for a, c in zip(R, R[1:]):
            A, B = P(sg*a[0], a[1], .1), P(sg*c[0], c[1], .1); valjak(S, (A+B)/2, osaZ(B-A), a[2]*s, (B-A).length*1.12, "bela", n=8, r2=c[2]*s); kugla(S, B, c[2]*s*1.12, "bela", nl=5, nm=8)   # zglob
        for dx in (-.55, 0, .55):                                                                     # tri prsta
            d = (SD*sg*(dx+.12)+Zv).normalized(); valjak(S, P(sg*.97, 1.52, .1)+d*.2*s, osaZ(d), .085*s, .3*s, "bela", n=6, r2=.025*s)
        kugla(U, P(sg*.2, 1.52, .46), .135*s, "crna", nl=5, nm=8, sz=1.5)
    kugla(U, P(0, 1.06, .42), .2*s, "crna", nl=5, nm=8, sz=1.6)
    return 2.05*s
VRHOVI["Ghost"] = vrh_duh

def main4():
    bpy.ops.wm.read_factory_settings(use_empty=True); os.makedirs(OUT+"/fbx", exist_ok=True); ma = J.mat_atlas(); nb = neon("Sjaj_beli", (255, 255, 255)); gx = 0
    for b in TELA:
        P = dict(TELA[b]); P.update(ret="Common", H=H, vrh="runda"); d, info = J.jela(b, P)
        zmin = min(v.z for v in d["Deblo"].v); d["Sjaj"] = d.pop("Svetlo")
        for mm in d.values():
            for v in mm.v: v.z -= zmin
        U, S = M(), M(); VRHOVI[PAR[b]](U, S, PT["s"]*1.35); mv = neon("Sjaj_"+b, BOJE[b])
        if b == "Zapad":
            o = [J.obj("Vrh_Ghost", U, ma), J.obj("Vrh_Ghost_Sjaj", S, nb)]
            for q in o: q.select_set(True)
            bpy.context.view_layer.objects.active = o[0]
            bpy.ops.export_scene.fbx(filepath=OUT+"/fbx/Vrh_Ghost.fbx", use_selection=True, apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y',
                                     add_leaf_bones=False, mesh_smooth_type='FACE', path_mode='STRIP', object_types={'MESH'}, bake_anim=False)
            for q in o:
                v = [x.co for x in q.data.vertices]; mn = [min(p[i] for p in v) for i in range(3)]; mx = [max(p[i] for p in v) for i in range(3)]
                c = [(x+y)/2 for x, y in zip(mn, mx)]; r = [y-x for x, y in zip(mn, mx)]
                print("MERE", q.name, "c", [round(c[0], 4), round(c[2], 4), round(-c[1], 4)], "s", [round(r[0], 4), round(r[2], 4), round(r[1], 4)], "tris", sum(len(p.vertices)-2 for p in q.data.polygons))
            for q in o: bpy.data.objects.remove(q)
        o = [J.obj(f"Jela_{b}_Deblo", d["Deblo"], ma), J.obj(f"Jela_{b}_Iglice", d["Iglice"], ma), J.obj(f"Jela_{b}_Sjaj", d["Sjaj"], mv), J.obj(f"Jela_{b}_Vrh", U, ma), J.obj(f"Jela_{b}_VrhSjaj", S, mv)]
        pt = PT["pt"]-Zv*(zmin+0.05); print("VRH", b, [round(x, 3) for x in pt])
        for q in o[3:]: q.location = pt
        for q in o: q.location.x += gx
        gx += 12
    json.dump({b: dict(obris_boja=BOJE[b]) for b in TELA}, open(OUT+"/fs.json", "w"))
    bpy.ops.wm.save_as_mainfile(filepath=OUT+"/_radno_vrh4.blend")
main4()
