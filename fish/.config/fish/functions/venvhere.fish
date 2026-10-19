function venvhere --description 'Activate the .venv in the current (or given) directory'
    set -l dir .
    if test (count $argv) -gt 0
        set dir $argv[1]
    end
    if not test -f $dir/.venv/bin/activate.fish
        echo "venvhere: 没有找到 $dir/.venv/bin/activate.fish" >&2
        return 1
    end
    source $dir/.venv/bin/activate.fish
end
