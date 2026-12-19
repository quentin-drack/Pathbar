// Run from the repository root with Node and FFmpeg. These are website tools only.
import {mkdirSync,writeFileSync,readFileSync,copyFileSync,rmSync} from "node:fs";
import {execFileSync} from "node:child_process";
const base="https://quentin-drack.github.io/Pathbar/";
const git="https://github.com/quentin-drack/Pathbar";
const version="0.4.2";
const zip=git+"/releases/download/v"+version+"/Pathbar-"+version+".zip";
const out="dist/pages/";
const media="docs/media/";
rmSync(out,{force:true,recursive:true});
mkdirSync(out,{recursive:true});
for(const f of ["icon","path","split","grid","search","social"])copyFileSync(media+f+".png",out+f+".png");
for(const f of ["style.css","demo.js"])copyFileSync("site/"+f,out+f);
for(const f of ["pathbar","search"]) {
  execFileSync("ffmpeg",["-loglevel","error","-i",media+f+".gif","-map_metadata","-1","-vf","fps=25,format=yuv420p","-c:v","libx264","-preset","slow","-crf","15","-movflags","+faststart",out+f+".mp4"]);
}
writeFileSync(out+".nojekyll","");
const urls=[];
for (const fr of [false,true]) for (const guide of [false,true]) {
  const t=(en,frText)=>fr?frText:en;
  const enPath=guide?"paste-file-path-mac/":"";
  const frPath=guide?"fr/coller-chemin-mac/":"fr/";
  const path=t(enPath,frPath), url=base+path;
  const root="../".repeat(path.split("/").length-1)||"./";
  const home=root+t("","fr/");
  const lang=t("en","fr");
  const tutorial=root+t("paste-file-path-mac/","fr/coller-chemin-mac/");
  const title=guide?t("How to paste a file path on Mac | Pathbar","Coller un chemin de fichier sur Mac | Pathbar"):t("Pathbar — Native dual-pane file manager for macOS","Pathbar — Gestionnaire de fichiers à deux panneaux pour Mac");
  const description=guide?t("Use Go to Folder in Finder or paste a file path in Pathbar. Watch how to reveal a file, copy it beside the original and undo the copy.","Ouvre un dossier dans le Finder ou colle un chemin dans Pathbar. Retrouve le fichier sélectionné, copie-le dans le deuxième panneau puis annule la copie."):t("A free, open-source macOS file manager with an editable address bar, two panes and tabs. Paste a path, find a file and return to your search. Built in Swift and AppKit.","Un gestionnaire de fichiers libre et natif pour macOS. Colle un chemin, retrouve le fichier sélectionné et travaille dans deux dossiers côte à côte.");
  const meta={"@context":"https://schema.org",name:guide?title:"Pathbar",url,description,inLanguage:lang,creator:{"@type":"Person",name:"Quentin Drack",url:"https://github.com/quentin-drack"},...(guide?{"@type":"VideoObject",duration:"PT10S",thumbnailUrl:base+"split.png",contentUrl:base+"pathbar.mp4",uploadDate:"2026-12-19T11:10:00+01:00"}:{"@type":"SoftwareApplication",operatingSystem:"macOS 13+",softwareVersion:version,applicationCategory:"UtilitiesApplication",license:git+"/blob/main/LICENSE",offers:{"@type":"Offer",price:"0",priceCurrency:"USD"}})};
  const cases=[
    ["split",t("Dual pane","Deux panneaux"),t("Copy between Studio and Delivery in two panes.","Copie entre les dossiers Studio et Delivery dans deux panneaux.")],
    ["path",t("Address bar","Adresse"),t("Location notes.md selected in its parent folder.","Location notes.md sélectionné dans son dossier.")],
    ["search",t("Search","Recherche"),t("Four results for Cove in four subfolders.","Quatre résultats pour Cove dans quatre sous-dossiers.")],
    ["grid",t("Grid","Grille"),t("Project files and thumbnails in grid view.","Fichiers et miniatures du projet en grille.")]
  ];
  const readme=git+"/blob/main/"+t("README.md","docs/README.fr.md");
  const template=readFileSync("site/"+t("en","fr")+".html","utf8").split("<!-- GUIDE -->");
  const demo=`<div class="showcase">
  <a id="zoom" href="${root}split.png"><img id="shot" width="1160" height="640" fetchpriority="high" src="${root}split.png" alt="${cases[0][2]}"></a>
  <div class="switcher" role="group" aria-label="${t("Preview","Aperçu")}">${cases.map(([id,label,alt],i)=>`<button data-image="${root}${id}.png" data-alt="${alt}" aria-pressed="${i===0}">${label}</button>`).join("")}</div>
  </div>`;
  const values={home,root,tutorial,zip,version,git,readme,demo};
  const content=template[guide?1:0].replace(/\{\{(\w+)\}\}/g,(_,name)=>{if(!values[name])throw Error(name);return values[name]});
  const header=`<!doctype html>
<html lang="${lang}"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title}</title>
<meta name="description" content="${description}">
<meta name="author" content="Quentin Drack">
${path ? '' : '<meta name="google-site-verification" content="xV8EwYmQacGe4ZJbHBd5LZlOTCQ0e_LCg6S6lPCYt8c">'}
<link rel="canonical" href="${url}">
<link rel="alternate" hreflang="en" href="${base+enPath}">
<link rel="alternate" hreflang="fr" href="${base+frPath}">
<link rel="alternate" hreflang="x-default" href="${base+enPath}">
<link rel="icon" href="${root}icon.png"><link rel="stylesheet" href="${root}style.css">
<meta property="og:url" content="${url}"><meta property="og:type" content="${guide?'video.other':'website'}">
<meta property="og:title" content="${title}"><meta property="og:description" content="${description}">
<meta property="og:site_name" content="Pathbar by Quentin Drack"><meta property="og:locale" content="${t('en_US','fr_FR')}">
<meta property="og:image" content="${base}social.png"><meta property="og:image:width" content="1280"><meta property="og:image:height" content="640">
<meta property="og:image:alt" content="${cases[0][2]}">
<meta name="twitter:card" content="summary_large_image"><meta name="twitter:image" content="${base}social.png">
<script type="application/ld+json">${JSON.stringify(meta)}</script>
<script defer src="${root}demo.js"></script>
</head><body>
<a class="skip" href="#main">${t("Skip to content","Aller au contenu")}</a>
<header><a class="brand" href="${home}"><img width="42" height="42" alt="" src="${root}icon.png">Pathbar</a>
<nav aria-label="${t('Main','Navigation principale')}"><a class="optional" href="${tutorial}">${t("Video guide","Démo vidéo")}</a><a class="optional" href="${home}#install">Installation</a><a hreflang="${t('fr','en')}" lang="${t('fr','en')}" href="${root+t(frPath,enPath)}">${t("Français","English")}</a><a class="github" href="${git}">GitHub ↗</a></nav></header>`;
  const footer=`<footer><span>Pathbar ${t("by","par")} <a href="https://github.com/quentin-drack">Quentin Drack</a></span><nav aria-label="${t('Resources','Ressources')}"><a href="${readme}">README</a><a href="${git}/blob/main/LICENSE">MIT</a><a href="${git}/issues">${t("Report a bug","Signaler un bug")}</a></nav></footer>
</body></html>`;
  mkdirSync(out+path,{recursive:true});
  writeFileSync(out+path+"index.html",header+content+footer);
  urls.push(url);
}
writeFileSync(out+"sitemap.xml",'<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'+urls.map(u=>'<url><loc>'+u+'</loc></url>').join('\n')+'\n</urlset>\n');
