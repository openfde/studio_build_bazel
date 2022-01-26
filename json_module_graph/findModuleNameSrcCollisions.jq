# CMD: Finds all modules whose name is equal to the name of one of its input
# files.

include "library";

def isActionInputMatch($name): getActionInputs | split("/") | last | . == $name
;

[.[] | select(nonNullAction) | select(isActionInputMatch(.Name)) | .Name] | sort_by(.) | unique