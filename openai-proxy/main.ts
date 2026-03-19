/**
 * OpenAI API 中转站 - 支持 Codex CLI
 * 部署到 Deno Deploy: https://dash.deno.com
 * 
 * 功能：
 * 1. API 代理转发
 * 2. Token 辅助提取页面（访问 /token-helper）
 */

import { createProxyHandler, DEFAULT_API_KEYWORDS } from "./proxy.ts";

// ============ 配置区 ============
const TARGET_API_HOST = "https://api.openai.com";

// 从环境变量读取 API Key（安全方式）
const getApiKey = () => {
  return Deno.env.get("API_KEY") || "";
};

// 支持的 API 路径关键字
const API_KEYWORDS = DEFAULT_API_KEYWORDS;

// ============ Token 辅助页面 HTML ============

const TOKEN_HELPER_HTML = `<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Codex CLI auth.json 生成器</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 600px; margin: 0 auto; padding: 20px; background: #1a1a2e; color: #eee; }
    h1 { color: #10a37f; font-size: 22px; }
    h2 { color: #10a37f; font-size: 18px; margin-top: 24px; }
    .card { background: #16213e; border-radius: 12px; padding: 20px; margin: 16px 0; }
    button { background: #10a37f; color: white; border: none; padding: 14px 28px; border-radius: 8px; font-size: 16px; cursor: pointer; width: 100%; margin: 8px 0; }
    button:hover { background: #0d8a6a; }
    .token-box { background: #0d0d1a; border: 1px solid #333; border-radius: 8px; padding: 12px; font-family: monospace; font-size: 11px; word-break: break-all; margin: 12px 0; max-height: 300px; overflow-y: auto; user-select: all; }
    .copy-btn { background: #4a4a6a; padding: 8px 16px; font-size: 14px; width: auto; }
    .success { color: #10a37f; }
    .warning { color: #f5a623; }
    .error { color: #e74c3c; }
    .step { display: flex; align-items: flex-start; margin: 12px 0; }
    .step-num { background: #10a37f; color: white; width: 28px; height: 28px; border-radius: 50%; display: flex; align-items: center; justify-content: center; margin-right: 12px; flex-shrink: 0; font-size: 14px; }
    .note { background: #2a2a4a; border-left: 3px solid #f5a623; padding: 12px; margin: 16px 0; font-size: 14px; }
    .tip { background: #1a3a2e; border-left: 3px solid #10a37f; padding: 12px; margin: 16px 0; font-size: 14px; }
    code { background: #0d0d1a; padding: 2px 6px; border-radius: 4px; font-size: 12px; }
    a { color: #10a37f; }
    .url-box { background: #0d0d1a; border: 1px solid #10a37f; border-radius: 8px; padding: 12px; margin: 12px 0; font-family: monospace; font-size: 14px; text-align: center; word-break: break-all; }
    .info-row { display: flex; justify-content: space-between; padding: 4px 0; border-bottom: 1px solid #2a2a4a; font-size: 13px; }
    .info-label { color: #888; }
    .info-value { color: #10a37f; font-family: monospace; }
    textarea { width:100%; height:120px; background:#0d0d1a; border:1px solid #333; border-radius:8px; padding:12px; color:#eee; font-family:monospace; font-size:11px; box-sizing:border-box; }
  </style>
</head>
<body>
  <h1>Codex CLI auth.json 生成器</h1>

  <div class="card">
    <h2>Step 1: 获取 Session 数据</h2>
    <div class="step">
      <div class="step-num">1</div>
      <div>在 iPhone Safari 中登录 <a href="https://chatgpt.com" target="_blank">chatgpt.com</a></div>
    </div>
    <div class="step">
      <div class="step-num">2</div>
      <div>登录后在地址栏访问：</div>
    </div>
    <div class="url-box">https://chat.openai.com/api/auth/session</div>
    <div class="step">
      <div class="step-num">3</div>
      <div><strong>全选并复制</strong>页面显示的全部 JSON 内容，粘贴到下方</div>
    </div>
  </div>

  <div class="card">
    <h2>Step 2: 粘贴 Session JSON</h2>
    <p style="font-size:13px;color:#aaa;">粘贴从 Session API 获取的 <strong>完整 JSON</strong>（包含 user 和 accessToken）</p>
    <textarea id="sessionInput" placeholder='粘贴完整的 Session JSON，格式如：&#10;{"user":{...},"expires":"...","accessToken":"eyJ..."}'></textarea>
    <button onclick="generateAuthJson()">生成 auth.json</button>
    <div id="errorMsg" style="display:none;margin-top:8px;" class="error"></div>

    <div id="infoArea" style="display:none;margin-top:16px;">
      <h4 style="color:#888;margin-bottom:8px;">解析到的用户信息：</h4>
      <div class="info-row"><span class="info-label">Email</span><span class="info-value" id="infoEmail">-</span></div>
      <div class="info-row"><span class="info-label">User ID</span><span class="info-value" id="infoUserId">-</span></div>
      <div class="info-row"><span class="info-label">Token Expires</span><span class="info-value" id="infoExpires">-</span></div>
    </div>

    <div id="resultArea" style="display:none;margin-top:16px;">
      <h4 class="success">auth.json 内容（直接复制保存）：</h4>
      <div class="token-box" id="authJsonOutput"></div>
      <button class="copy-btn" onclick="copyAuthJson()">复制 auth.json</button>
      <span id="copyStatus" style="margin-left:8px;font-size:13px;"></span>
    </div>
  </div>

  <div class="card">
    <h2>Step 3: 保存到电脑</h2>
    <p>将上方生成的内容保存为文件：</p>
    <div class="token-box" style="font-size:13px;">
Windows: C:\\Users\\你的用户名\\.codex\\auth.json<br>
macOS/Linux: ~/.codex/auth.json
    </div>
    <div class="tip">
      <strong>提示：</strong>如果 .codex 文件夹不存在，请先手动创建。
    </div>
  </div>

  <div class="note">
    <strong>安全提醒：</strong><br>
    Token 是敏感信息，请勿分享给他人！<br>
    Token 有效期约 14 天，过期需重新获取并替换 auth.json。
  </div>

  <script>
    // base64url 编码（不带 padding）
    function base64urlEncode(str) {
      return btoa(str).replace(/\\+/g, '-').replace(/\\//g, '_').replace(/=+$/, '');
    }

    // base64url 解码
    function base64urlDecode(str) {
      str = str.replace(/-/g, '+').replace(/_/g, '/');
      while (str.length % 4) str += '=';
      return atob(str);
    }

    // 解析 JWT payload
    function parseJwtPayload(jwt) {
      const parts = jwt.split('.');
      if (parts.length !== 3) return null;
      try {
        return JSON.parse(base64urlDecode(parts[1]));
      } catch(e) {
        return null;
      }
    }

    // 构造 Codex CLI 需要的 id_token JWT
    function buildIdToken(email, userId, accountId, planType) {
      const header = { alg: 'RS256', typ: 'JWT' };
      const now = Math.floor(Date.now() / 1000);
      const payload = {
        sub: userId || 'user-proxy',
        iss: 'https://auth0.openai.com/',
        aud: 'DRivsnm2Mu42T3KOpqdtwB3NYviHYzwD',
        iat: now,
        exp: now + 86400 * 30,
        email: email,
        chatgpt_plan_type: planType || 'plus',
        chatgpt_account_id: accountId || null
      };

      const h = base64urlEncode(JSON.stringify(header));
      const p = base64urlEncode(JSON.stringify(payload));
      // 签名部分用占位符（Codex CLI 不验证签名，只解析 payload）
      const s = base64urlEncode('proxy-generated-token');
      return h + '.' + p + '.' + s;
    }

    function showError(msg) {
      const el = document.getElementById('errorMsg');
      el.textContent = msg;
      el.style.display = 'block';
      document.getElementById('resultArea').style.display = 'none';
      document.getElementById('infoArea').style.display = 'none';
    }

    function generateAuthJson() {
      document.getElementById('errorMsg').style.display = 'none';
      const raw = document.getElementById('sessionInput').value.trim();
      if (!raw) { showError('请先粘贴 Session JSON'); return; }

      // 尝试解析为 JSON
      let sessionData;
      try {
        sessionData = JSON.parse(raw);
      } catch(e) {
        // 也许用户只粘贴了 accessToken（纯 JWT 字符串）
        if (raw.startsWith('eyJ') && raw.split('.').length === 3) {
          sessionData = { accessToken: raw };
        } else {
          showError('JSON 格式错误，请粘贴完整的 Session API 返回内容。错误: ' + e.message);
          return;
        }
      }

      // 提取 accessToken
      const accessToken = sessionData.accessToken;
      if (!accessToken) {
        showError('未找到 accessToken 字段。请确保粘贴的是 Session API 的完整返回内容。');
        return;
      }

      // 验证 accessToken 是有效 JWT
      if (accessToken.split('.').length !== 3) {
        showError('accessToken 不是有效的 JWT 格式（应有三段 xxx.xxx.xxx）');
        return;
      }

      // 从 session 和 JWT 中提取用户信息
      let email = '';
      let userId = '';
      let accountId = '';
      let planType = 'plus';

      // 从 session JSON 的 user 对象提取
      if (sessionData.user) {
        email = sessionData.user.email || '';
        userId = sessionData.user.id || '';
      }

      // 从 accessToken JWT payload 补充信息
      const jwtPayload = parseJwtPayload(accessToken);
      if (jwtPayload) {
        // OpenAI 的 accessToken 通常有嵌套的 profile 信息
        const profile = jwtPayload['https://api.openai.com/profile'];
        if (profile && !email) {
          email = profile.email || '';
        }
        const auth = jwtPayload['https://api.openai.com/auth'];
        if (auth) {
          if (!userId) userId = auth.user_id || '';
          if (auth.poid) accountId = auth.poid;
        }
        // 直接的 sub 字段
        if (!userId && jwtPayload.sub) userId = jwtPayload.sub;
      }

      if (!email) {
        email = 'user@chatgpt.proxy';
      }

      // 显示解析到的信息
      document.getElementById('infoEmail').textContent = email;
      document.getElementById('infoUserId').textContent = userId || '(auto)';
      document.getElementById('infoExpires').textContent = sessionData.expires || '(unknown)';
      document.getElementById('infoArea').style.display = 'block';

      // 构造 id_token（包含 Codex CLI 需要的 claims）
      const idToken = buildIdToken(email, userId, accountId, planType);

      // 生成完整的 auth.json（Codex CLI 要求的格式）
      const authJson = JSON.stringify({
        tokens: {
          id_token: idToken,
          access_token: accessToken,
          refresh_token: '',
          account_id: accountId || null
        },
        last_refresh: new Date().toISOString()
      }, null, 2);

      document.getElementById('authJsonOutput').textContent = authJson;
      document.getElementById('resultArea').style.display = 'block';
    }

    function copyAuthJson() {
      const text = document.getElementById('authJsonOutput').textContent;
      navigator.clipboard.writeText(text).then(() => {
        document.getElementById('copyStatus').textContent = '已复制!';
        setTimeout(() => { document.getElementById('copyStatus').textContent = ''; }, 2000);
      });
    }
  </script>
</body>
</html>`;

const handleRequest = createProxyHandler({
  targetApiHost: TARGET_API_HOST,
  getApiKey,
  apiKeywords: API_KEYWORDS,
  tokenHelperHtml: TOKEN_HELPER_HTML,
});

// ============ 启动服务 ============

Deno.serve(handleRequest);
