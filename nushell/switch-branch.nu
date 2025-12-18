let repo_name = (git rev-parse --show-toplevel | path basename)
let prompt = "Pick branch in " + $repo_name
let current_branch = git rev-parse --abbrev-ref HEAD
let branches = git branch | split row "\n" | each {|name| 
    let trimmed = $name | str trim | split row " " | last  
    let highlighted = if $trimmed == $current_branch  {
      $"{{ Color \"5\" \"0\" \"--> ($trimmed)\" }}" | gum format -t template
    } else {
      $"($trimmed)"
    }
    $highlighted 
} | str join "\n"
echo $branches

let branch = $branches | gum filter --limit 1 --strict --header $prompt | str trim | split row " " | last
echo "selected" $branch
if ($branch != "") {
  git checkout $branch
}

zellij action close-pane
