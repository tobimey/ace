# Explicit settings win over presets. Unknown values and conflicting keys stay for review.
def translate($from; $key; $values):
  getpath($from) as $old |
  if ($old|type) == "string" and ($values|has($old)) and (.autonomy|has($key)|not)
  then .autonomy[$key] = $values[$old] | delpaths([$from])
  else . end;

if length != 1 or (.[0]|type) != "object" then error("expected one settings object") else .[0] end |
. as $original |
(if (.autonomy|type) == "string" then
  ({"low":"none","medium":"obvious","high":"reasonable"}[.autonomy] // error("unknown autonomy level")) as $fixes |
  {review_fixes:$fixes,ready_approved_tickets:(.autonomy=="high"),close_rejected_tickets:(.autonomy=="high")}
else null end) as $preset |
if $preset then del(.autonomy) else . end |
translate(["review","fixes"]; "review_fixes"; {"none":"none","simple-only":"obvious","all":"reasonable"}) |
translate(["who_sets_ready"]; "ready_approved_tickets"; {"person":false,"planning-agents":true}) |
if $preset then .autonomy = ($preset + .autonomy) else . end |
. as $updated |
[del(."$schema") | paths as $p |
 select(($defaults|getpath($p[0:-1])|type)=="object" and ($defaults|getpath($p[0:-1])|has($p[-1])|not)) |
 $p|join(".")] as $review |
{updated:$updated,config_changes:($original!=$updated),review:$review,
 upgrade_warnings:($review + (if $original!=$updated then ["legacy settings"] else [] end))}
