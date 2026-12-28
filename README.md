# 小星星積木

給 4 到 7 歲孩子的 iPad 積木。照著星星，拼出小狗、向日葵和暴龍，也可以自由拼。不連網、沒有廣告、沒有內購。

Little Star Blocks: toy bricks for children aged 4 to 7, on iPad.

產品頁：<https://linzeyan.github.io/LittleStarBlocks/>

## 功能

- **挑形狀。** 畫面先用半透明的積木排出整個形狀，一次只拼最下面那一層。星星停在要放的位置，靠近就會自己對準。放錯地方，積木會回到右邊，不扣分。
- **拼好會動起來。** 小狗搖尾巴，向日葵隨風搖，火箭飛上天再回來，暴龍張開大嘴吼一聲。點一下可以再看一次。
- **自由拼。** 選顏色、拿積木，拖到星球上就會卡住，每種積木都可以一直拿。點一下拼好的積木會轉向，拖出星球就拿掉。可以復原，下次打開作品還在。
- **往上疊。** 先在盤子裡點一塊積木，再一直點同一個地方，塔就一層一層長高。鏡頭會跟著往上走，積木不會越來越小。上下滑旁邊的天空，可以回到星球；兩指縮小，可以看整座塔。
- **面板可以收起來。** 顏色和積木各有一個箭頭，按一下收到角落，星球就變大；再按同一個地方就打開。收起來也能繼續疊剛才選的積木。
- **把自己拼的存成形狀。** 按一下愛心，作品就排到架子最前面，下次可以照著再拼一次。不要了可以刪掉。
- **兩指放大縮小。** 兩種模式都可以。拼好一個形狀，或下一塊的位置跑出畫面時，會自己回到看得到全部的大小。
- **不識字也能玩。** 停下來太久，會有一隻手示範怎麼拖。不想拖，也可以先點積木，再點要放的地方。
- **每放一塊，響一個音。** 一塊接一塊，放出來的就是〈小星星〉。

## 安裝

[在 App Store 免費下載](https://apps.apple.com/app/%E5%B0%8F%E6%98%9F%E6%98%9F%E7%A9%8D%E6%9C%A8/id6852456276)。需要 iPad 和 iPadOS 15 以上，橫向使用。

## 隱私

App 不連網、不要求權限，也不收集資料。孩子拼的作品只存在這台 iPad。詳見 [PRIVACY.md](PRIVACY.md)。

## 從原始碼建置

需要 Xcode 27 和 [XcodeGen](https://github.com/yonaskolb/XcodeGen)。`LittleStarBlocks.xcodeproj` 由 `project.yml` 產生，不進版控。

```bash
make setup      # 安裝工具和 pre-push hook
make run        # 建置並在模擬器打開
make check      # 格式檢查、單元測試、UI 測試
make device     # 用 USB 裝到 iPad
make help       # 所有指令
```

要裝到自己的 iPad，把 `project.yml` 的 `DEVELOPMENT_TEAM` 換成你的 Team ID。聲音已經放在 repo 裡，建置時不需要下載；`make sounds` 會從原始來源重做，需要旁邊有同作者的 `LittleStarMusic` 和 `animal` 兩個 repo。

## 加一個形狀

在 `LittleStarBlocks/Resources/Figures/` 加一個文字檔，檔名開頭的數字是排列順序。一行一塊積木：

```
name 小狗
show bark
part body
b12 white -2 -3 0 1
part tail
pivot tail 0 2.4 -2.5
b12 orange -1 -3 2 0
```

| 寫法 | 意思 |
|---|---|
| `b12 white -2 -3 0 1` | 種類、顏色、x、z、第幾層、轉幾個 90 度 |
| `part tail` | 之後的積木屬於尾巴，拼好後可以自己動 |
| `pivot tail 0 2.4 -2.5` | 尾巴繞著哪一點動 |
| `show bark` | 拼好後的表演：`bark`、`drive`、`quack`、`sway`、`fly`、`wave`、`roar`、`dance` |

積木種類：

| 名稱 | 是什麼 |
|---|---|
| `b11`、`b12`、`b13`、`b14`、`b22`、`b23`、`b24`、`b44` | 一般積木，數字是深和寬各幾格 |
| `slope`、`roof`、`arch`、`corner` | 斜面、屋頂、拱門、圓角 |
| `round`、`pillar`、`cone`、`dome` | 大圓柱、細圓柱、尖頂、圓頂 |
| `eye`、`snout`、`mouth`、`beak` | 眼睛、鼻子、嘴巴、鳥嘴 |
| `ear`、`horn`、`crown`、`paw` | 耳朵、角、皇冠、腳掌 |
| `wheels`、`window`、`door`、`flag` | 輪子、窗戶、門、旗子 |
| `flower`、`tree`、`star`、`heart` | 花、樹、星星、愛心 |

`roof`、`cone`、`dome`、`ear`、`horn`、`crown`、`flag`、`flower`、`tree`、`star`、`heart` 上面不能再疊；`slope` 的斜面、`corner` 的圓角、`beak` 的鳥嘴和 `wheels` 的輪子上也不行。顏色有 `red`、`orange`、`yellow`、`green`、`blue`、`purple`、`pink`、`white`。`make test` 會檢查每塊積木都放得上去。

## 來源與授權

- 音符：[Versilian Community Sample Library](https://github.com/sgossner/VCSL) 的馬林巴，CC0 1.0
- 小狗的叫聲：Wikimedia Commons [George vuf 1996.ogg](https://commons.wikimedia.org/wiki/File:George_vuf_1996.ogg)，Broadbeer，公有領域
- 小鴨的叫聲：Wikimedia Commons [Ducks snatching.ogg](https://commons.wikimedia.org/wiki/File:Ducks_snatching.ogg)，Bert76，CC0 1.0
- 暴龍的吼聲：Wikimedia Commons [Grizzly bear sound effect.wav](https://commons.wikimedia.org/wiki/File:Grizzly_bear_sound_effect.wav)，Zagzav12，CC0 1.0
- 其他聲音、積木和圖示都是自己做的。〈小星星〉的旋律是公有領域

小星星積木和 LEGO 公司沒有關係。

## 問題回報

請到 [Issues](https://github.com/linzeyan/LittleStarBlocks/issues) 留言。

## 贊助

贊助完全自願，不會解鎖任何功能。除了 Ko-fi，也可以用 [USDT 或 BTC](https://linzeyan.github.io/zh-tw/support/)。

<a href="https://ko-fi.com/C7A32D2NFU"><img height="36" src="https://storage.ko-fi.com/cdn/kofi6.png?v=6" alt="Buy Me a Coffee at ko-fi.com"></a>
