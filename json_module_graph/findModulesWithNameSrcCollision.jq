# CMD: Finds all modules whose name is equal to the name of one of its input
# files.

include "library";

def isActionInputMatch($name; $blueprintPath): . as $actionInput | getFilePath as $inputPath |
$actionInput | split("/") | last | . == $name and $inputPath == $blueprintPath
;

def isActionInputsMatch($name; $blueprint): getActionInputs as $actionInputs |
$blueprint | getFilePath as $blueprintPath | $actionInputs | isActionInputMatch($name; $blueprintPath)
;

[.[] | select(nonNullAction) | select(isActionInputsMatch(.Name; .Blueprint)) | .Name] | sort_by(.) | unique
