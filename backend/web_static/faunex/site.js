"use strict";
const $ = (id) => document.getElementById(id);
function node(tag, text, className) {
  const el = document.createElement(tag);
  if (text !== undefined) el.textContent = String(text);
  if (className) el.className = className;
  return el;
}
function safeMedia(value, allowExternal) {
  try {
    const url = new URL(value, location.origin);
    if (url.origin === location.origin || (allowExternal && url.protocol === "https:")) return url.href;
  } catch (_) {}
  return "";
}
function picture(url, alt, external) {
  const src = url && safeMedia(url, external);
  if (!src) return node("div", undefined, "placeholder");
  const image = node("img");
  image.src = src; image.alt = alt; image.loading = "lazy";
  image.addEventListener("error", () => image.replaceWith(node("div", undefined, "placeholder")), {once:true});
  return image;
}
function videoCard(row) {
  const card = node("article", undefined, "tile"), detail = node("div", undefined, "detail");
  const video = node("video");
  const src = safeMedia(row.playback_url, true);
  if (src && video.canPlayType("application/vnd.apple.mpegurl")) {
    video.src = src; video.controls = true; video.preload = "none"; video.playsInline = true;
    const poster = safeMedia(row.poster_url, true); if (poster) video.poster = poster;
    video.addEventListener("play", () => document.querySelectorAll("video").forEach(other => { if(other !== video) other.pause(); }));
    card.append(video);
  } else {
    card.append(picture(row.poster_url, "Animal video preview", true));
    detail.append(node("p", "Video playback requires a compatible browser or the FAUNEX app.", "muted"));
  }
  detail.append(node("h3", row.creator_name || "Animal creator"), node("p", row.caption || ""), node("p", String(row.likes_count || 0) + " likes · " + String(row.comments_count || 0) + " comments", "muted"));
  card.append(detail); return card;
}
function listingCard(row) {
  const card = node("article", undefined, "tile"), detail = node("div", undefined, "detail");
  const photos = Array.isArray(row.photo_urls) ? row.photo_urls : [];
  card.append(picture(photos[0], row.title || "Animal listing", false));
  let price = "";
  try { price = new Intl.NumberFormat(undefined, {style:"currency", currency:row.currency}).format(row.price_minor/100); } catch (_) {}
  detail.append(node("h3", row.title || "Animal listing"), node("p", [row.species?.name, row.region, row.seller_name].filter(Boolean).join(" · "), "muted"), node("strong", price), node("p", row.description || ""));
  card.append(detail); return card;
}
function collection({key, endpoint, render, query}) {
  let page = 1, generation = 0, busy = false;
  const grid = $(key+"-grid"), status = $(key+"-status"), more = $(key+"-more");
  async function load(reset=false) {
    if (busy && !reset) return;
    if (reset) { generation++; page=1; grid.replaceChildren(); }
    const token = generation; busy = true; more.hidden=true; status.textContent="Loading…";
    const params = new URLSearchParams({page:String(page)});
    const q = query?.(); if(q) params.set("q",q);
    try {
      const response = await fetch(endpoint+"?"+params, {credentials:"omit",headers:{"Accept":"application/json"}});
      if(!response.ok) throw new Error("Request failed");
      const data=await response.json();
      if(token!==generation) return;
      if(!Array.isArray(data.results)) throw new Error("Unexpected response");
      for(const row of data.results) grid.append(render(row));
      status.textContent=grid.children.length ? "" : "Nothing to show yet. Check back when reviewed content is available.";
      page++; more.hidden=!data.next;
    } catch (_) {
      if(token===generation) {status.textContent="Content could not load. Check your connection and retry.";more.hidden=false;}
    } finally { if(token===generation) busy=false; }
  }
  more.addEventListener("click",()=>load());
  load(true);
  return load;
}
const search=collection({key:"video",endpoint:"/api/v1/feed/videos/",render:videoCard,query:()=>$("query").value.trim()});
$("video-search").addEventListener("submit",event=>{event.preventDefault();search(true);});
collection({key:"market",endpoint:"/api/v1/listings/",render:listingCard});