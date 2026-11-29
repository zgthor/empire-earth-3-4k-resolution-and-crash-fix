# Empire Earth III: fix for 4K and crashes

Two fixes for Empire Earth III (2007) on modern PCs. Tested on the GOG version, Windows 11, RTX 5080, 4K monitor.

| Problem | Cause | What the fix does |
|---|---|---|
| The game closes while a skirmish/game is loading (`EE3.exe`, error `0xc0000005`) | EE3 is a 32-bit program. Without the *Large Address Aware* flag it can only use 2 GB of memory, and with high settings it runs out while loading the map. | Turns on the flag in `EE3.exe` (the game can then use 4 GB). |
| The resolution list stops at 1920x1080 / 1920x1200 | The list comes from a compiled table, `ZZInstallationBDB\Release\DbDisplayMode.bdb`, which the game copies to `%APPDATA%`. Editing `DbDisplayMode.csv` inside `zips\db.zip` does nothing. | Adds new resolutions to both copies of that table. |

Resolutions added: 2560x1080, 2560x1440, 2560x1600, 3440x1440, 3200x1800, 3840x1600, 3840x2160, 3840x2400, 5120x1440, 5120x2160, 5120x2880. The game only lists the ones your monitor supports.

## How to use

1. Close the game.
2. Download this repository (green **Code** button → **Download ZIP**) and unzip it.
3. Double-click **`Apply-Fix.bat`**. If the game is in `Program Files`, Windows asks for administrator permission.
4. Open the game → **Game Options** → pick the new resolution.

To set the resolution without opening the menu, run this in PowerShell from the fix folder:

```powershell
.\EE3-Fix.ps1 -Resolution 3840x2160
```

If the game is not found automatically, add `-GamePath "C:\path\to\Empire Earth III"`.

## Undo

Double-click **`Undo-Fix.bat`**. Before it changes a file, the fix saves the original with the `.ee3fix-backup` suffix, and undo puts those files back.

## Notes

- The interface does not scale up: at 4K the menus and HUD are small. 2560x1440 is a good middle ground.
- If GOG Galaxy "verifies/repairs" the game, it puts the original files back. Run the fix again.
- Running the fix more than once is safe: it skips what is already done.
- Ultrawide (21:9, 32:9) resolutions were added but not tested.
- The fix contains no game files: it changes the files of your own installation.

---

# Empire Earth III: correção para 4K e crashes (PT-BR)

| Problema | Causa | O que o fix faz |
|---|---|---|
| O jogo fecha ao carregar uma skirmish/partida (`EE3.exe`, erro `0xc0000005`) | O EE3 é de 32 bits e, sem a flag *Large Address Aware*, só usa 2 GB de memória. Com gráficos altos, a memória acaba ao carregar o mapa. | Liga a flag no `EE3.exe` (o jogo passa a poder usar 4 GB). |
| A lista de resoluções para em 1920x1080 / 1920x1200 | A lista vem de uma tabela compilada, `ZZInstallationBDB\Release\DbDisplayMode.bdb`, que o jogo copia para o `%APPDATA%`. Editar o `DbDisplayMode.csv` dentro do `zips\db.zip` não muda nada. | Acrescenta as resoluções novas nas duas cópias da tabela. |

**Como usar:** feche o jogo, baixe este repositório (**Code** → **Download ZIP**), descompacte e dê dois cliques em **`Apply-Fix.bat`**. Depois escolha a resolução em **Game Options**. Para desfazer, use **`Undo-Fix.bat`**.

A interface não aumenta junto com a resolução: em 4K os menus ficam pequenos. Se a GOG Galaxy "reparar" o jogo, rode o fix de novo.

## License

MIT
