# CMD: Finds all modules whose input files cross package boundaries.

include "library";

def getFilePath: sub("(?<p>.*)\\/.*"; "\(.p)")
;

def getBlueprintPaths:
[.[] | .Blueprint | getFilePath] | sort_by(.) | unique | map({(.):""}) | add
;

def getNonNullActionModules:
[.[] | select(nonNullAction)]
;

def getOutputsOfModule:
[.Module.Actions | .[] | .Outputs | if . == null then [] else . end | .[]]
;

def getOutputsOfModules($nonNullActionModules):
$nonNullActionModules | map({(.Name):getOutputsOfModule}) | add
;

def getDepOutputs($outputsOfModules):
. as $depName |
if in($outputsOfModules) then ($outputsOfModules | ."\($depName)")
else [] end | .[]
;

def getDepOutputsOfModule($outputsOfModules):
[.Deps | .[] | .Name | getDepOutputs($outputsOfModules)]
| map({(.):""}) | add
;

def isFilePathMatch($blueprintPath; $allBlueprintPaths):
  def _isFilePathMatch($blueprintPath; $allBlueprintPaths):
    if in($allBlueprintPaths) and . != $blueprintPath
    then true
    elif (contains("/") | not) then false
    elif (. as $filePath | $blueprintPath | contains($filePath)) then false
    else (getFilePath | _isFilePathMatch($blueprintPath; $allBlueprintPaths))
    end
  ;
  _isFilePathMatch($blueprintPath; $allBlueprintPaths)
;

def isActionInputMatch($outputsOfModules; $allBlueprintPaths):
. as $moduleVariant | .Blueprint | getFilePath as $blueprintPath |
$moduleVariant | getDepOutputsOfModule($outputsOfModules) as $depOutputs |
$moduleVariant | getActionInputs | select(in($depOutputs) | not) |
getFilePath | isFilePathMatch($blueprintPath; $allBlueprintPaths)
;

getBlueprintPaths as $allBlueprintPaths |
getNonNullActionModules as $nonNullActionModules |
getOutputsOfModules($nonNullActionModules) as $outputsOfModules |
[$nonNullActionModules | .[] |
select(isActionInputMatch($outputsOfModules; $allBlueprintPaths)) |
.Name] | sort_by(.) | unique
