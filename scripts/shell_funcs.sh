#!/bin/bash
# shell_funcs.sh - A collection of bash functions to facilitate my research workflow
# Author: Branko Meeus, lastfirst[at]gmail[dot]com
# License: DoWTFYouWant
#
# USAGE
#     set vim flavor and source in .bashrc to acces functions


VIM="gvim"
REPOS=($(ls -d /home/bmeeus/Documents/Overleaf/*/ | grep -v tmp/$))
REPOS+=( /home/bmeeus/dotfiles /home/bmeeus/TLabTemplates /home/bmeeus/PycharmProjects/symresearch /home/bmeeus/PycharmProjects/stoch_imp )
TDIR=/home/bmeeus/dotfiles/templates
NDIR=/home/bmeeus/research/notes
OBS=/home/bmeeus/Documents/Obsidian_Vaults/General
TODAY=$(date +%Y-%m-%d)

# StartDay
# --------------------------------------------------------------------------------------
# Creates note dir and files, opens daily note and obsidian, updates system every monday
#
# ARGUMENTS
#    -a date	Use Xournal notebook of previous date to append to.
#		Options:
#		    -empty: Use notebook of last workday
#		    -1-9: Use notebook of 1-9 days ago
#		    -YYYY-mm-dd: Use notebook of date specified
# EXIT CODES
#   0	Succes
#   1	Incorrect date passed  
# --------------------------------------------------------------------------------------
StartDay () {
    APPEND=false

    # update on mondays
    if [[ $(date +%u) -eq 1 ]]
    then
	sudo apt upgrade && sudo apt update
    fi

    # Parse options
    while getopts ":a:" opt; do
	case $opt in
	    a) # Append to last note with variable date 
		APPEND=true
		case $OPTARG in
		    [1-9]) # Set previous date to X days ago
			PREVDATE=$(date +%Y-%m-%d --date "$OPTARG days ago")
			;;
		    *)
			# Set previous date to specified date
			if [[ $OPTARG =~ ^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$  ]]
			then
			    PREVDATE=$OPTARG
			else
			    echo "ERROR date must be empty, single digit, or YYYY-mm-dd"
			    exit 1
			fi
			;;
		esac
		;;
	    :)
		case $OPTARG in
		    a) # Default for previous date is last workday
			APPEND=true
			if [[ $(date +%u) -eq 1 ]]
			then
			    PREVDATE=$(date +%Y-%m-%d --date 'last Fri')
			else
			    PREVDATE=$(date +%Y-%m-%d --date 'yesterday')
			fi
			;;
		    *)
			echo ERROR option $OPTARG needs argument
			;;
		esac
		;;
	esac
    done

    # Make notes dir
    mkdir -p $NDIR/$TODAY; cd $NDIR/$TODAY
    # Create xournal notebook
    if [[ $APPEND = true ]]; then
	echo Appending to Notebook of $PREVDATE
	cp $NDIR/$PREVDATE/note.xopp note.xopp
    else
	cp $TDIR/template_DN.xopp note.xopp
    fi
    export NBOPENED=false

    # Create Tex notebook
    cp $TDIR/template_DN.tex note.tex
    export TNBOPENED=false

    # Create daily note
    cd $OBS 
    git pull
    cp $TDIR/template_DN.md ./Dailies/$TODAY.md
    
    # Open obsidian and daily note
    gnome-terminal --tab -- bash -c "/snap/obsidian/current/app/obsidian --no-sandbox"
    vim ./Dailies/$TODAY.md
}

# DN
# --------------------------------------------------------------------------------------
# Opens Daily Note
# --------------------------------------------------------------------------------------
DN () {
    OpenObs ./Dailies/$TODAY.md
    exit
}

# NB
# --------------------------------------------------------------------------------------
# Opens Xournal notebook
# --------------------------------------------------------------------------------------
NB () {
    exprort NBOPENED=true
    gnome-terminal --tab -- bash -c "xournalpp /home/bmeeus/research/notes/$TODAY/note.xopp"
}

# TNB
# --------------------------------------------------------------------------------------
# Opens Tex notebook
# --------------------------------------------------------------------------------------
TNB () {
    export TNBOPENED=true
    cd /home/bmeeus/research/notes/
    $VIM $TODAY/note.tex
}

check_staged () {
    # Update the index
    git update-index -q --ignore-submodules --refresh
    err=0

    # Disallow unstaged changes in the working tree
    if ! git diff-files --quiet --ignore-submodules --
    then
	echo "In $1: you have unstaged changes."
	err=1
    fi

    # Disallow uncommitted changes in the index
    if ! git diff-index --cached --quiet HEAD --ignore-submodules --
    then
	echo "In $1: your index contains uncommitted changes." 
	err=1
    fi

    if [ $err = 1 ]
    then
	return 1
    fi
}

EndDay () {
    IGNORE=0 
    OLDDIR=$PWD
    while getopts "i" opt; do
	case $opt in
	    i) echo ignoring uncommitted changes; IGNORE=1  ;;
	esac 
    done

    if [[ $IGNORE = 0 ]]
    then
	err=0
	for repo in "${REPOS[@]}"; do
	    cd $repo
	    result="${repo%"${repo##*[!/]}"}" # multi-trailing-/ trim
	    (check_staged "${result##*/}")
	    if [[ $? = 1 ]]
	    then
		err=1
	    fi
	done
	if [[ $err = 1 ]]
	then
	    echo Please commit them or run script with -i option
	    cd $OLDDIR
	    return 1
	fi
    fi 
    
    if [[ $TNBOPENED = false ]] && [[ $NBOPENED = false ]]
    then
	rm -rf $NDIR/$TODAY
    fi

    cd $OBS
    git add -A && git commit -m "Daily commit $TODAY" && git push
    poweroff
}

CleanDailies () {

    if ! [[ $# -eq 2 ]]
    then
	echo You must give two arguments, YYYY and MM to be cleaned.
	exit 1
    elif ! [[  $1 =~ ^[0-9][0-9][0-9][0-9]$   ]]
    then
	echo First argument must be year in YYYY format	    
	exit 1
    elif ! [[  $2 =~ ^[0-9][0-9]$   ]]
    then
	echo Second argument must be month in MM format	    
	exit 1
    fi

    OLDDIR=$PWD

    # Extract year and month from args
    Y=$1
    M=$2

    # Move to dailies folder and make monthly folder
    cd $OBS/Dailies
    mkdir -p $Y/$M

    # Move all daily notes of selected month
    mv $Y-$M* ./$Y/$M

    cd $OLDDIR
}

OpenObs () {
    if [[ $# -eq 1 ]]
    then
	cd $OBS
	vim $1
    else
	echo Please specify exactly one file to open.
    fi
}

MoveWithLink () {
    if ! [[ $# -eq 2 ]]
    then
       echo First specify file, then destination 
    fi

    OLDDIR=$PWD
    mv ./$1 $2$1
    ln -s $2$1 "$OLDDIR/$1"
}

LinkResearch () {
    OLDDIR=$PWD
    if [[ $1 == "-h" ]]
    then
	echo 'Specify project (default PWD) then select note'        
	return 0
    fi

    if [[ $# -eq 0 ]]
    then
        PROJ=$PWD
    elif [[ $# -eq 1 ]]
    then
        PROJ=$1
    fi
    echo "Linking to $PROJ"
    PS3="Select which note to link: "
    select NOTE in NB TNB BOTH OTHER
    do
        case $NOTE in
            NB)
		ln -s $NDIR/$TODAY/note.xopp "$PROJ/note_$TODAY.xopp"
		break
                ;;
	    TNB)
		cp $TDIR/note_compile.tex $NDIR/$TODAY/note_compile.tex
		cd $NDIR/$TODAY/
		latexmk ./note_compile.tex -auxdir=./aux -outdir=$PROJ -jobname="note_$TODAY" -silent
		rm -rf ./aux/
		rm note_compile.tex
		cd $OLDDIR
		break
	        ;;
	    BOTH)
		ln -s $NDIR/$TODAY/note.xopp "$PROJ/note_$TODAY.xopp"
		cp $TDIR/note_compiler.tex $NDIR/$TODAY/note_compiler.tex
		latexmk note_compiler.tex -auxdir=./aux -outdir=$PROJ -jobname="note_$TODAY"
		break
	        ;;
            *)
                break
            ;;
        esac
	break
    done   
    return 0
}
