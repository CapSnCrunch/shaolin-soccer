"""Rebuild the GLBs, render a face study and regenerate both shots without any windows."""
from pathlib import Path
import sys,runpy
base=Path(__file__).parent
sys.path.insert(0,str(base))
runpy.run_path(str(base/'build_models.py'))
sys.argv.append('--director')
import storm_preview as stage
sys.argv.remove('--director')
a=stage.player('striker')[0]
stage.cam.location=stage.V((.43,-1.38,1.69))
stage.cam.rotation_euler=(stage.V((0,0,1.57))-stage.cam.location).to_track_quat('-Z','Y').to_euler()
stage.cam.data.lens=53
stage.sc.cycles.samples=4
stage.sc.render.filepath=str(stage.root/'previews'/'striker-detail.png')
stage.bpy.ops.render.render(write_still=True)
stage.sc.cycles.samples=1
a.location.x=100
runpy.run_path(str(base/'goal_preview.py'))
sys.argv.remove('--director')
runpy.run_path(str(base/'storm_preview.py'))
