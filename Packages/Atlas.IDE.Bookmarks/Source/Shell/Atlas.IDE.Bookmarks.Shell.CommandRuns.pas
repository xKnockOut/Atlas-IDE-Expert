/// <summary>Abläufe der Befehle des Moduls Lesezeichen, als Routinen für die Befehlstabelle.</summary>
/// <remarks>
/// Jede Routine ruft einen Dienst des Features Marks. Delphi weist die Methode eines Interface keiner Methodenreferenz
/// zu, deshalb stehen hier Routinen; Atlas.IDE.Bookmarks.Shell.Commands trägt sie in seine Tabellen ein. Nach dem
/// Abmelden (UseMarks(nil)) bleiben sie ohne Wirkung. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Shell.CommandRuns;

interface

uses
  Atlas.IDE.Bookmarks.Marks.Contract.Services;

/// <summary>Dienste, die die Befehle rufen; nil beim Abmelden.</summary>
procedure UseMarks(const AMarks: IAtlasMarksServices);
/// <summary>Dienste der laufenden Anmeldung; nil ohne.</summary>
function Marks: IAtlasMarksServices;
/// <summary>Befehl: Notiz an der Zeile anlegen oder bearbeiten.</summary>
procedure RunNoteAdd;
/// <summary>Befehl: Notiz an der Zeile löschen.</summary>
procedure RunNoteDelete;
/// <summary>Befehl: Liste aller Notizen des Projekts.</summary>
procedure RunNoteList;
/// <summary>Befehl: geänderte Zeile der Notiz bestätigen (#3334).</summary>
procedure RunNoteConfirm;
/// <summary>Befehl: verwaiste Notiz an die Zeile heften (#3334).</summary>
procedure RunNotePin;
/// <summary>Befehl: verwaiste Notiz ihrer Methode nachziehen (#3334).</summary>
procedure RunNoteMove;
/// <summary>Befehl: Notiz als TODO einfügen (#3336).</summary>
procedure RunNoteTodo;
/// <summary>Befehl: aus der Notiz ein Issue anlegen (#3336).</summary>
procedure RunNoteIssue;
/// <summary>Befehl: Notiz als Kommentar an ein Issue (#3336).</summary>
procedure RunNoteComment;
/// <summary>Befehl: Lesezeichen setzen (#622).</summary>
procedure RunBookmarkAdd;
/// <summary>Befehl: Gehe zu Lesezeichen (#622).</summary>
procedure RunBookmarkGoTo;
/// <summary>Befehl: Fenster „Lesezeichen“ (#622).</summary>
procedure RunBookmarkWindow;
/// <summary>Befehl: nächstes offenes Lesezeichen der Gruppe (#2557).</summary>
procedure RunBookmarkNextOpen;
/// <summary>Befehl: Stelle merken (#2563).</summary>
procedure RunPlacePush;
/// <summary>Befehl: zur gemerkten Stelle zurück (#2563).</summary>
procedure RunPlacePop;
/// <summary>Befehl: Liste der gemerkten Stellen (#2563).</summary>
procedure RunPlaceList;
/// <summary>Befehl: schnelles Lesezeichen setzen bzw. entfernen (#1104).</summary>
procedure RunQuickToggle;
/// <summary>Befehl: nächstes Lesezeichen der Datei (#1104).</summary>
procedure RunQuickNext;
/// <summary>Befehl: voriges Lesezeichen der Datei (#1104).</summary>
procedure RunQuickPrevious;
/// <summary>Befehl: Rundgang aufnehmen (#2551).</summary>
procedure RunTourRecord;
/// <summary>Befehl: Stelle zum Rundgang hinzufügen (#2551).</summary>
procedure RunTourAddStep;
/// <summary>Befehl: Rundgang abspielen (#2551).</summary>
procedure RunTourPlay;
/// <summary>Befehl: Rundgang löschen (#2551).</summary>
procedure RunTourDelete;

implementation

var
  GMarks: IAtlasMarksServices;

procedure UseMarks(const AMarks: IAtlasMarksServices);
begin
  GMarks := AMarks;
end;

function Marks: IAtlasMarksServices;
begin
  Result := GMarks;
end;

procedure RunNoteAdd;
begin
  if GMarks <> nil then
  begin
    GMarks.Notes.AddOrEdit;
  end;
end;

procedure RunNoteDelete;
begin
  if GMarks <> nil then
  begin
    GMarks.Notes.DeleteAtLine;
  end;
end;

procedure RunNoteList;
begin
  if GMarks <> nil then
  begin
    GMarks.Notes.ShowList;
  end;
end;

procedure RunNoteConfirm;
begin
  if GMarks <> nil then
  begin
    GMarks.NoteActions.ConfirmAtCursor;
  end;
end;

procedure RunNotePin;
begin
  if GMarks <> nil then
  begin
    GMarks.NoteActions.PinOrphan;
  end;
end;

procedure RunNoteMove;
begin
  if GMarks <> nil then
  begin
    GMarks.NoteActions.MoveOrphan;
  end;
end;

procedure RunNoteTodo;
begin
  if GMarks <> nil then
  begin
    GMarks.NoteHandoff.TodoAtCursor;
  end;
end;

procedure RunNoteIssue;
begin
  if GMarks <> nil then
  begin
    GMarks.NoteHandoff.IssueAtCursor;
  end;
end;

procedure RunNoteComment;
begin
  if GMarks <> nil then
  begin
    GMarks.NoteHandoff.CommentAtCursor;
  end;
end;

procedure RunBookmarkAdd;
begin
  if GMarks <> nil then
  begin
    GMarks.Bookmarks.AddBookmark;
  end;
end;

procedure RunBookmarkGoTo;
begin
  if GMarks <> nil then
  begin
    GMarks.Bookmarks.GoToBookmark;
  end;
end;

procedure RunBookmarkWindow;
begin
  if GMarks <> nil then
  begin
    GMarks.Bookmarks.ShowWindow;
  end;
end;

procedure RunBookmarkNextOpen;
begin
  if GMarks <> nil then
  begin
    GMarks.Groups.NextOpen;
  end;
end;

procedure RunPlacePush;
begin
  if GMarks <> nil then
  begin
    GMarks.Places.Push;
  end;
end;

procedure RunPlacePop;
begin
  if GMarks <> nil then
  begin
    GMarks.Places.Pop;
  end;
end;

procedure RunPlaceList;
begin
  if GMarks <> nil then
  begin
    GMarks.Places.ShowList;
  end;
end;

procedure RunQuickToggle;
begin
  if GMarks <> nil then
  begin
    GMarks.Quick.QuickToggle;
  end;
end;

procedure RunQuickNext;
begin
  if GMarks <> nil then
  begin
    GMarks.Quick.NextBookmark;
  end;
end;

procedure RunQuickPrevious;
begin
  if GMarks <> nil then
  begin
    GMarks.Quick.PreviousBookmark;
  end;
end;

procedure RunTourRecord;
begin
  if GMarks <> nil then
  begin
    GMarks.Tours.RecordTour;
  end;
end;

procedure RunTourAddStep;
begin
  if GMarks <> nil then
  begin
    GMarks.Tours.AddStep;
  end;
end;

procedure RunTourPlay;
begin
  if GMarks <> nil then
  begin
    GMarks.Tours.PlayTour;
  end;
end;

procedure RunTourDelete;
begin
  if GMarks <> nil then
  begin
    GMarks.Tours.DeleteTour;
  end;
end;

end.
