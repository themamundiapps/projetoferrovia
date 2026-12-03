# Junta os módulos de src/shared num único script Luau (sem Roblox) para simular a economia.
import re, sys, pathlib
raiz = pathlib.Path(__file__).resolve().parents[2] / "src" / "shared"
mods = ["Tarifas", "Loja", "Economia", "Monumentos", "Dados/Brasil", "Dados/EUA", "Dados/Europa"]
out = ["local Vector2 = {} ; Vector2.__index = Vector2 ; function Vector2.new(x, y) return setmetatable({X = x or 0, Y = y or 0}, Vector2) end ; Vector2.__add = function(a, b) return Vector2.new(a.X + b.X, a.Y + b.Y) end ; Vector2.__sub = function(a, b) return Vector2.new(a.X - b.X, a.Y - b.Y) end ; Vector2.__mul = function(a, b) if type(a) == 'number' then return Vector2.new(a * b.X, a * b.Y) elseif type(b) == 'number' then return Vector2.new(a.X * b, a.Y * b) end return Vector2.new(a.X * b.X, a.Y * b.Y) end ; Vector2.__div = function(a, b) return Vector2.new(a.X / b, a.Y / b) end ; Vector2.Magnitude = 0", "local Color3 = {new = function(...) return {...} end, fromRGB = function(...) return {...} end, fromHex = function(x) return x end}", "local __mods = {}", "local __cache = {}",
       "local function __req(n) if __cache[n] == nil then __cache[n] = __mods[n]() end return __cache[n] end",
       # Idioma falso: sempre português, sem serviços do Roblox
       "__mods['Idioma'] = function() local I = {atual='pt'} function I.L(pt,en) return pt end function I.t(x) return type(x)=='table' and x.pt or x end function I.T(k) return k end return I end"]
for m in mods:
    src = (raiz / f"{m}.luau").read_text()
    src = re.sub(r'require\(script\.Parent:WaitForChild\("(\w+)"\)\)', r'__req("\1")', src)
    src = src.replace("--!strict", "")
    nome = m.split("/")[-1]
    out.append(f"__mods['{nome}'] = function()\n{src}\nend")
out.append((pathlib.Path(__file__).parent / "sim.luau").read_text())
pathlib.Path("/tmp/sim_bundle.luau").write_text("\n".join(out))
