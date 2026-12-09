using Markdown

root = dirname(@__DIR__)
docs = joinpath(root, "docs")
style = """
body{font:18px/1.65 system-ui,sans-serif;max-width:54rem;margin:2rem auto;padding:0 1.5rem 4rem;color:#203d36;background:#faf9f3}
h1,h2,h3{line-height:1.22}h1{font-size:2.4rem}h2{margin-top:2rem}a{color:#096c65}nav{border-bottom:1px solid #bbb;padding-bottom:1rem}
pre{background:#183b35;color:#fff;padding:1rem;overflow:auto;border-radius:5px}code{font-size:.9em}table{border-collapse:collapse;display:block;overflow:auto}th,td{padding:.5rem;border-bottom:1px solid #bbc9c3;text-align:left}img{max-width:100%}
@media print{body{font-size:11pt;background:white}nav{display:none}pre{white-space:pre-wrap;color:black;background:#eee}}
"""
for name in ("START_HERE", "RELOCATION", "SAC_WITH_OBSPY", "METHODS", "INPUTS_OUTPUTS", "VIDEO_SCRIPT", "DATA_SOURCES")
    source = read(joinpath(docs, name * ".md"), String)
    title = first(split(source, '\n'))[3:end]
    body = sprint(show, MIME"text/html"(), Markdown.parse(source))
    body = replace(body, r"href=\"([A-Z_]+)\.md(#[^\"]*)?\"" => s"href=\"\1.html\2\"")
    html = """<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>$title</title><style>$style</style></head><body><nav><a href="START_HERE.html">Walkthrough</a> · <a href="SAC_WITH_OBSPY.html">Prepare SAC</a> · <a href="METHODS.html">Methods</a> · <a href="INPUTS_OUTPUTS.html">Settings</a> · <a href="RELOCATION.html">Relocation</a></nav>$body</body></html>"""
    write(joinpath(docs, name * ".html"), html)
end
