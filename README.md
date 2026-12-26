# todo

My take at a todo-app with [Blood](https://github.com/anomalyco/blood)

## Build

```sh
direnv allow
blood build -o todo
```

also supports

```sh
nix run .
```

## Usage

| Command                   | Action                            |
| ------------------------- | --------------------------------- |
| `./todo` or `./todo list` | Show all tasks                    |
| `./todo add "buy milk"`   | Add a task (quote multiple words) |
| `./todo done 1`           | Mark task 1 as done               |
| `./todo rm 1`             | Remove task 1                     |

Task numbers come from the list and shift down after `rm`.
An invalid command or task number prints the usage line and exits with status 1.
