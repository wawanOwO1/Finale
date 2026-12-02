#!/bin/sh
# Usage: overlay.sh <raw.avi> <out.mp4>
IN="$1"; OUT="$2"
FB="C\\:/Windows/Fonts/impact.ttf"
FS="C\\:/Windows/Fonts/segoeuib.ttf"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$IN")
FADE_OUT=$(awk "BEGIN{print $DUR-1.2}")
ON="enable='gte(t,3.5)'"
OFF="enable='lt(t,3.5)'"
# Centre title card for the first 3.5 s, then a compact badge in the bottom-left corner.
VF="scale=1920:1080:flags=lanczos,\
drawbox=x=0:y=1006:w=530:h=74:color=black@0.62:t=fill:$ON,\
drawbox=x=0:y=1006:w=8:h=74:color=0xF2B53A@1:t=fill:$ON,\
drawtext=fontfile='$FB':text='PROTOTYPE 1':fontsize=46:fontcolor=white:x=26:y=1018:$ON,\
drawtext=fontfile='$FS':text='WORK IN PROGRESS':fontsize=26:fontcolor=0xF2B53A:x=296:y=1031:$ON,\
drawbox=x=0:y=ih/2-150:w=iw:h=300:color=black@0.6:t=fill:$OFF,\
drawtext=fontfile='$FB':text='PROTOTYPE 1':fontsize=150:fontcolor=white:x=(w-tw)/2:y=h/2-120:alpha='if(lt(t,0.4),t/0.4,if(gt(t,3.1),max(0,(3.5-t)/0.4),1))':$OFF,\
drawtext=fontfile='$FS':text='WORK IN PROGRESS':fontsize=56:fontcolor=0xF2B53A:x=(w-tw)/2:y=h/2+55:alpha='if(lt(t,0.6),max(0,(t-0.2)/0.4),if(gt(t,3.1),max(0,(3.5-t)/0.4),1))':$OFF,\
fade=t=in:st=0:d=0.6,fade=t=out:st=$FADE_OUT:d=1.2"
ffmpeg -y -v error -i "$IN" -vf "$VF" -af "afade=t=in:st=0:d=0.6,afade=t=out:st=$FADE_OUT:d=1.2" \
  -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart "$OUT"
