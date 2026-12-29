"""Packt src/ in Mitternachtsfeuer.rbxmx (Datei zum Reinziehen in Roblox Studio)."""
from pathlib import Path
R = Path(__file__).resolve().parent.parent
def src(n): 
    s = (R/"src"/n).read_text(); assert "]]>" not in s
    return f'<ProtectedString name="Source"><![CDATA[{s}]]></ProtectedString>'
def item(cls, ref, name, extra="", kids=""):
    return f'<Item class="{cls}" referent="{ref}"><Properties><string name="Name">{name}</string>{extra}</Properties>{kids}</Item>\n'
kids = (item("ModuleScript","R1","Einstellungen",src("Einstellungen.luau"))
  + item("RemoteEvent","R2","Ausloesen")
  + item("Script","R3","Server",'<token name="RunContext">1</token>'+src("Server.server.luau"))
  + item("Script","R4","Client",'<token name="RunContext">2</token>'+src("Client.client.luau"))
  + item("Folder","R5","Daten","","".join(item("ModuleScript","D"+f.stem[5:],f.stem,src("daten/"+f.name)) for f in sorted((R/"src/daten").glob("*.luau")))))
(R/"Mitternachtsfeuer.rbxmx").write_text('<roblox version="4">\n'+item("Folder","R0","Mitternachtsfeuer","",kids)+'</roblox>\n')
