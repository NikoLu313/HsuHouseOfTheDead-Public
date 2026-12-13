# 許氏鬼屋 · Hsu’s House of the Dead

**「缺了姓的人請跟燈走。」**

末班車站的吞票獸咬走了你的姓。一路追到渡口，等著接你的，是一尾張著大嘴的紙魚。牠嘴裡亮著一盞燈。

《許氏鬼屋》是一款用**許氏注音**打怪的繁體中文打字遊戲。按下詞牌的第一個鍵鎖定怪物，打完一個字爭取時間，打完整個詞擊退牠。遇到首領，你得在倒數結束前，親手把這段鬼故事打下去。

[**免費下載 v0.7.0 · Windows x64（ZIP）**](https://github.com/NikoLu313/HsuHouseOfTheDead-Public/releases/download/v0.7.0/HsuHouseOfTheDead-v0.7.0-win64.zip) · [版本說明與 SHA-256](https://github.com/NikoLu313/HsuHouseOfTheDead-Public/releases/tag/v0.7.0) · [看 v0.5.2 的 30 秒實機預告](media/station-trailer.mp4?raw=true)

解壓縮整個 ZIP，雙擊 `HsuHouseOfTheDead.exe`，再切到**英文輸入**。遊戲直接讀取按鍵，不用安裝 Godot 或許氏輸入法。第一次玩可以從首頁打開「操作說明」，查看許氏鍵位對照表。

![紙燈渡口的引魂魚燈，第一句「昨夜水淹過第一級石階」已經開始倒數](media/paper-fish.png)

## v0.7.0 新關卡｜紙城夜渡

打完深海沉城的 3-3，搭渡船進入第四大關。想先逛紙城？首頁就有兩個入口，都可以直接選新關卡。

| 關卡 | 「屍潮模式」快捷鍵 | 「直接挑戰 BOSS」對手 |
| --- | --- | --- |
| 4-1 紙燈渡口 | `0` | 引魂魚燈 |
| 4-2 紙紮巷 | `-` | 剪影匠 |
| 4-3 紅轎祠 | `=` | 朱轎娘 |

**想練單字，先試紙紮巷。** 首頁選「屍潮模式」，按主鍵盤的 `-`。每張牌只打一個字，怪物會從兩側逼近。例如畫面左邊的「印」，依序按 `E` → `N` → `J` 就能擊退牠。遊戲會依手速、準確率與擊退時剩下的時間調整節奏。連續打得又快又準，還可能引來增援。

![紙紮巷屍潮實機畫面，選一張字牌開始打字](media/paper-alley.png)

**想練長句，去紅轎祠。** 首頁選「直接挑戰 BOSS」→「4-3 朱轎娘」。留意花轎的四角，每打完一句，就有一角往下沉。你可以預讀下一句，打完四句再回顧整篇。下一輪首領會回滿血，你則帶著剩下的體力與分數繼續挑戰。

![設定集放大檢視紅轎祠的朱轎娘](media/paper-bride.png)

## 三條故事線，從末班車站一路追到無字印刷所

選「開始遊戲」，穿過**末班車站、古堡血月、深海沉城、紙城夜渡**，在無字印刷所迎戰三階段的最終首領。四大關共 12 景，途中會遇到 39 種小怪。

每趟正篇會走上「缺姓」、「影子」或「鈴聲」其中一條故事線。打字時可以回看上一句。關卡入口、首領登場和終戰變身時會自動存檔，下次選「接關」就能沿著同一條線繼續。

12 位關底首領加上 3 個終戰型態，各有 9 篇四句故事，合計 **135 篇**。「直接挑戰 BOSS」會另外記住每位對手出過的篇目，九篇都出過才重新洗牌。

**想看清楚場景和怪物？** 在「設定集」點圖或按空白放大，用 `←` `→` 翻頁、`PgUp` `PgDn` 換場景。按 `F11` 切換全螢幕。在暫停畫面或設定集按 `F3`，可以切換完整動態、簡化動態和靜態背景。

## 先試著打出「波」

屍潮裡看到「B/P 波」時，兩種讀法都能選中同一隻怪。第一鍵就算進這個字，其他怪補位時也不會搶走目標。

| 讀法 | 依序按下 |
| --- | --- |
| ㄅㄛ | `B` → `H` → `空白` |
| ㄆㄛ | `P` → `H` → `空白` |

每個字都要用聲調鍵收尾。一聲按空白，二、三、四聲依序用 `D`、`F`、`J`，輕聲用 `S`。按錯時用 `Backspace` 退一鍵，按 `Esc` 暫停。

## 用原始碼啟動

1. 在 [Releases](https://github.com/NikoLu313/HsuHouseOfTheDead-Public/releases) 下載並解壓縮 `Source code`，或用 Git 複製這個專案。只想玩遊戲請選檔名有 `win64` 的 ZIP。
2. 開啟 **Godot 4.7.1 Standard**，在專案管理員選「匯入」，選取根目錄的 `project.godot`。
3. 等待素材匯入完成，按 **F5**，切到英文輸入。

從編輯器執行 Debug 版時，可在屍潮選關、暫停或敗北畫面按 `F2` 看本機戰報。提供下載的 Windows Release 版不記錄這份戰報，仍會保留接關進度、首領篇目與屍潮手速。

## 開發驗證

Windows 可執行 `VerifyRelease.cmd` 匯入素材並跑 21 套測試，涵蓋全關卡、接關、故事路線、首領動作與長文、許氏鍵位、異讀、屍潮調速、增援與戰報。預設使用 PATH 中的 `godot`。第一個參數可指定 Godot 編輯器執行檔，第二個參數可指定匯出的遊戲 EXE，以驗證內嵌資源。

其他平台可在專案根目錄執行單項測試，例如全關卡流程。

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/campaign_flow.gd
```

要自行匯出 Windows 版，請先安裝與編輯器版本相符的官方匯出範本，建立 `build` 資料夾，再執行以下指令。

```sh
godot --headless --path . --export-release "Windows Desktop" build/HsuHouseOfTheDead.exe
```

## 授權

### 程式碼

《許氏鬼屋》的自寫遊戲程式、許氏鍵位輸入與讀音判定、測試、著色器和工具腳本採用 MIT。使用、修改或散布時請保留著作權與授權聲明。[MIT 授權全文](LICENSE)

### 美術與詞庫資料

遊戲美術由 NikoLu313 規劃、選稿，搭配 AI 工具製作。素材包含 112 張 PNG／JPEG 與 12 份 SVG。遊戲美術與自編詞庫資料（首領長文、詞條、注音與異讀對照）均採 CC BY-NC 4.0。共用異讀與詞內標音資料見 [reading_rules.gd](scripts/reading_rules.gd) 的 `COMMON` 和 `IN_WORD`，讀音判定程式仍採 MIT。

歡迎非商業分享、改作。請標示「《許氏鬼屋》／NikoLu313」，附上授權連結，並註明是否修改。商業使用請另行取得同意。[素材與詞庫範圍](licenses/Content.txt) · [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/deed.zh-hant)

### 引擎與第三方元件

遊戲使用 Godot Engine 4.7.1。匯出的 Windows 版內含引擎與第三方元件的著作權及授權聲明。[Godot 與第三方聲明](licenses/Godot-Licenses.txt) · [Godot 授權說明](https://godotengine.org/license/)
