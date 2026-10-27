' course.bi - course content (modules, lessons, steps) loaded from data/course/*.txt.
' The format is described in docs/COURSE_FORMAT.md. Content is data; this module only
' loads, validates and evaluates answers. It has no user interface.
#pragma once
#include once "rules.bi"

Const STEP_TEXT = 0       ' explanation with an optional board
Const STEP_SQUARE = 1     ' click the square(s)
Const STEP_MOVE = 2       ' play a move (or a line of moves with automatic replies)
Const STEP_CHOICE = 3     ' multiple choice
Const STEP_PLAY = 4       ' play out a position against the engine until a goal is reached

Type CourseStep
    kind As Long
    fen As String
    marks As String        ' "e4:g d5:r" (g green, r red, b blue, y yellow)
    arrows As String       ' "e2e4:g"
    labels As Long         ' show square names on the board
    flip As Long
    expect As String       ' move/pattern alternatives, or squares
    lineMoves As String    ' "e2e4 e7e5 g1f3": user, reply, user, ...
    answer As Long         ' choice: 1-based correct option
    goal As String         ' play: "mate" | "promote" | "draw"
    maxMoves As Long
    graded As Long
    verify As Long         ' 1 = best: the expected move is the engine's best and unique; 2 = sound: every accepted move is good
    covers As String       ' placement test: lessons this item tests
    ' bilingual texts: index 0 = English, 1 = Hebrew
    txt(0 To 1) As String
    hint(0 To 1) As String
    okMsg(0 To 1) As String
    wrongMsg(0 To 1) As String
    explain(0 To 1) As String
    opts(0 To 1) As String     ' "A | B | C"
    specKeys As String         ' "|e2e3|d1h5|" moves with specific feedback
    specMsg(Any) As String     ' (2 per key: en, he)
    lineNo As Long
End Type

Type CourseLesson
    id As String
    moduleId As String
    title(0 To 1) As String
    objective(0 To 1) As String
    requires As String
    topic As String
    mistakes As String         ' tutor mistake categories this lesson teaches
    isTest As Long             ' module test / placement test: no hints, all graded
    firstStep As Long
    stepCount As Long
End Type

Type CourseModule
    id As String
    title(0 To 1) As String
    desc(0 To 1) As String
    requires As String
    firstLesson As Long
    lessonCount As Long
End Type

Declare Function Course_Load(ByRef dirPath As String, ByRef errMsg As String) As Boolean
Declare Function Course_ModuleCount() As Long
Declare Function Course_Module(ByVal i As Long) As CourseModule Ptr
Declare Function Course_LessonCount() As Long
Declare Function Course_Lesson(ByVal i As Long) As CourseLesson Ptr
Declare Function Course_FindLesson(ByRef id As String) As Long
Declare Function Course_Step(ByVal lessonIdx As Long, ByVal stepNo As Long) As CourseStep Ptr
Declare Function Course_StepText(t() As String, ByVal lang As Long) As String
Declare Function Course_SpecificFeedback(ByRef st As CourseStep, ByRef uci As String, ByVal lang As Long) As String
Declare Function Course_MatchMove(ByRef st As CourseStep, ByRef p As ChPos, ByRef m As ChMove) As Boolean
Declare Function Course_StepPos(ByRef st As CourseStep, ByRef p As ChPos) As Boolean
Declare Function Course_LessonForMistake(ByRef category As String) As Long
Declare Function Course_Validate(errs() As String) As Long
' a line token is a UCI move, or "a/b" alternatives (allowed for the last move of a line only)
Declare Function Course_LineFirst(ByRef tok As String) As String
Declare Function Course_LineTokMatches(ByRef tok As String, ByRef uci As String) As Boolean
' Play-out steps: 1 = goal reached, -1 = failed, 0 = continue. reasonKey names the text for the result.
Declare Function Course_PlayStatus(ByRef st As CourseStep, ByRef start As ChPos, ByRef p As ChPos, ByVal studentSide As Long, ByVal studentMoves As Long, ByRef reasonKey As String) As Long
Declare Function Course_SolutionMove(ByRef st As CourseStep, ByRef p As ChPos, ByRef m As ChMove) As Boolean
