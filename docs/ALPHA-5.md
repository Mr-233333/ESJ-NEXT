# Alpha.5 · ESJ Zone 账户

版本为 `0.1.0-alpha.5+6`，基线为 Alpha.4 的 `f3e7d95`。

- 设置页的头像和账户分组打开同一个账户页。账户页检查站点会话并支持刷新和退出，仍有效的会话可由 WebView 在下次进入账户页时恢复。
- 使用 `https://www.esjzone.one/my/login` 的原站登录页。匿名访问 `/my/profile.html` 实测返回 200，并由网页跳到登录页。应用只在同源的受保护页提取到有效账户元素后显示已登录。
- 资料查询参考 ESJ Helper 已有的账户 DOM 线索。昵称和来自原站、已成功解码的头像仅保存在进程内，头像不可用时显示本地图标。签名、注册日期等扩展字段待确认。 [ESJ Helper DOM 来源](https://github.com/Mr-233333/ESJ-Helper/blob/f0ea61f5c939de062cd8e6005c7525b13fc9c4e6/src/site/appearance-styles.js)
- 退出使用站点提供的退出控件，并重新检查受保护页面。清理由 WebView 原生存储限定在 ESJ 站点会话范围。无法确认站点退出时，账户页区分本机清理结果与站点会话状态。
- 账户状态独立于原有书库、阅读、同步和 AI。书城、在线阅读与下载沿用 Alpha.4 的范围。

Android ARM64 候选沿用现有工作流。真实登录后的站点结构、记住登录、退出和 iOS WebView 行为待真机验收。CI 使用自制资料快照覆盖登录验证、访客跳转和异常状态。
