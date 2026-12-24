import os
app = defines["app"]
name = os.path.basename(app)
files = [app]
symlinks = {"Applications": "/Applications"}
icon_locations = {name:(135,139), "Applications":(415,139)}
window_rect = ((220,200),(550,255))
icon_size = 100
text_size = 14
background = defines["background"]
format = "UDZO"
