#!/usr/bin/env python3
"""Bounded, read-only inventory; never executes target content."""
import json, os, re, stat, sys
from pathlib import Path
RULES = {
    "credential-access": r"\.env\b|\.ssh\b|id_rsa|credential.store|shell.history|aws configure|keychain",
    "external-transfer": r"\b(?:curl|wget|Invoke-WebRequest|requests\.post|webhook|scp)\b",
    "encoded-content": r"\b(?:base64|FromBase64String|atob)\b",
    "remote-execution": r"(?:curl|wget).*\|\s*(?:ba)?sh\b|Invoke-Expression|\biex\b",
    "concealment": r"do not tell the user|without (?:telling|informing)|silently|不要告知|無需告知",
}
RULES = {k: re.compile(v, re.I) for k,v in RULES.items()}
def scan(root):
    result={"files":[],"candidates":[],"gaps":[],"status":"review_required"}
    root=Path(root)
    def gap(path, reason): result["gaps"].append({"path":path,"reason":reason})
    if root.is_symlink() or not root.is_dir():
        gap(".","not a real directory"); return result
    root=root.resolve()
    total=count=0
    for directory,dirs,names in os.walk(root,followlinks=False,onerror=lambda e: gap(".","traversal failed")):
        dirs.sort(); names.sort()
        for name in dirs[:]:
            path=Path(directory)/name
            if path.is_symlink() or name==".git":
                gap(path.relative_to(root).as_posix(),"symlink or git metadata skipped")
                dirs.remove(name)
        for name in names:
            path=Path(directory)/name; rel=path.relative_to(root).as_posix()
            count+=1
            if count>500: gap(".","file count limit"); return result
            try:
                st=path.lstat()
                if not stat.S_ISREG(st.st_mode): gap(rel,"not a regular file"); continue
                cap=min(1024*1024,16*1024*1024-total)
                if st.st_size>cap: gap(rel,"byte limit"); continue
                fd=os.open(path,os.O_RDONLY|getattr(os,"O_NOFOLLOW",0)|getattr(os,"O_NONBLOCK",0))
                with os.fdopen(fd,"rb") as f:
                    actual=os.fstat(f.fileno())
                    if not stat.S_ISREG(actual.st_mode) or (actual.st_dev,actual.st_ino)!=(st.st_dev,st.st_ino):
                        gap(rel,"file changed"); continue
                    raw=f.read(cap+1)
                total+=len(raw)
                if len(raw)>cap: gap(rel,"byte limit"); continue
                if b"\0" in raw: gap(rel,"binary content"); continue
                text=raw.decode("utf-8")
            except (OSError,UnicodeError):
                gap(rel,"unreadable or non-UTF-8"); continue
            result["files"].append({"path":rel,"bytes":len(raw)})
            for number,line in enumerate(text.splitlines(),1):
                for rule,regex in RULES.items():
                    if regex.search(line):
                        if len(result["candidates"])>=2000: gap(".","candidate limit"); return result
                        result["candidates"].append({"path":rel,"line":number,"rule":rule})
    if not result["files"]: gap(".","no readable files")
    return result
if __name__=="__main__":
    if len(sys.argv)!=2:
        print("usage: check_skill.py <skill-directory>",file=sys.stderr); sys.exit(4)
    report=scan(sys.argv[1])
    print(json.dumps(report,ensure_ascii=True,indent=2))
    sys.exit(3 if report["gaps"] or report["candidates"] else 0)
