/// <summary>Texte der Projektaufgaben-Einrichtung auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte der Projektaufgaben-Einrichtung (#2298) auf Deutsch und Englisch, ohne Fenster prüfbar: Dialog, Befehl,
/// Meldungen. Die Sprache bestimmt Base (TAtlasStrings.Language); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.Tasks.Setup.Texts;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Setup.Contract,
  Atlas.IDE.Build.Tasks.Setup.Candidates,
  Atlas.IDE.Build.Tasks.Setup.Flow;

type
  TAtlasTaskSetupTextId = (
    Title, Found, FoundJoin, TargetLabel, TargetBeside, BeforeBuildWarn, ColumnCommand, ColumnGroup, ColumnMatcher,
    ColumnNote, GroupLabel, MatcherLabel, PreviewShow, PreviewHide, CreateOne, CreateMany, Cancel, NoteExists,
    NoteMandatory, NoteArgumentsDropped, NoCandidates, NothingNew, NoProject, DoneOne, DoneMany, Skipped,
    FailedUnreadable, FailedSyntax, FailedNotObject, FailedNotArray, FailedWrite, Command, TasksOff, NoGroupCheck);

  TAtlasTaskSetupTexts = class
  private
    /// <summary>Text, wenn das Anlegen scheiterte (Datei, JSON, Schreiben); '' = es gelang.</summary>
    class function FailureLine(const AResult: TAtlasTaskSetupResult): string; static;
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasTaskSetupTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasTaskSetupTextId; const AArgs: array of const): string; static;
    /// <summary>„Gefunden in Tools/ (15) und .github/workflows/ci.yml (1)“.</summary>
    class function FoundIn(const ALocations: TAtlasTaskLocations): string; static;
    /// <summary>„4 Aufgaben anlegen“ (Aufschrift des Knopfs); bei 0 ohne Zahl.</summary>
    class function CreateCaption(ACount: Integer): string; static;
    /// <summary>„atlas.json neben Atlas.groupproj“.</summary>
    class function TargetCaption(const ATarget: TAtlasTaskSetupTarget): string; static;
    /// <summary>Hinweis zu einem Vorschlag: „gibt es schon“, „braucht Parameter“, …; '' ohne.</summary>
    class function Note(const ACandidate: TAtlasTaskCandidate; AIsNew: Boolean): string; static;
    /// <summary>Meldung zum Ergebnis von Apply (Erfolg, Übersprungenes oder der Grund des Scheiterns).</summary>
    class function ResultLine(const AResult: TAtlasTaskSetupResult): string; static;
    /// <summary>Alle Texte des Dialogs für die Ziele ATargets (der Dialog kennt diese Unit nicht, Hosting).</summary>
    class function ForDialog(const ATargets: TAtlasTaskSetupTargets): TAtlasTaskSetupDialogTexts; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Setup.Json;

const
  cTexts: array[TAtlasLanguage, TAtlasTaskSetupTextId] of string = (
    ('Projektaufgaben einrichten · %s',
     'Gefunden in %s',
     ' und ',
     'Ziel:',
     'atlas.json neben %s',
     'vor dem Build: warn',
     'Befehl',
     'Gruppe',
     'Muster',
     'Hinweis',
     'Gruppe:',
     'Muster:',
     'Vorschau JSON',
     'Vorschau ausblenden',
     '1 Aufgabe anlegen',
     '%d Aufgaben anlegen',
     'Abbrechen',
     'gibt es schon',
     'braucht Parameter',
     'Argumente der CI nicht übernommen',
     'In %s gibt es keine Skripte (Tools, Scripts, Build, Wurzel) und keine CI-Schritte, die sich als Aufgabe eignen.',
     'Alle gefundenen Aufgaben gibt es schon.',
     'Kein Projekt geöffnet: Projektaufgaben gelten für ein Projekt oder eine Projektgruppe.',
     'Eine Projektaufgabe in %s angelegt.',
     '%d Projektaufgaben in %s angelegt.',
     'Schon vorhanden und unverändert: %s',
     '%s lässt sich nicht lesen; nichts geändert.',
     '%s ist kein gültiges JSON (Stelle %d); nichts geändert.',
     '%s beginnt nicht mit einem JSON-Objekt; nichts geändert.',
     'In %s ist tasks keine Liste; nichts geändert.',
     '%s konnte nicht geschrieben werden: %s',
     'Projektaufgaben einrichten …',
     'Projektaufgaben sind aus',
     'Keine Aufgabe der Gruppe check gewählt: „vor dem Build“ hat nichts zu tun.'),
    ('Set up project tasks · %s',
     'Found in %s',
     ' and ',
     'Target:',
     'atlas.json next to %s',
     'before the build: warn',
     'Command',
     'Group',
     'Pattern',
     'Note',
     'Group:',
     'Pattern:',
     'Preview JSON',
     'Hide preview',
     'Create 1 task',
     'Create %d tasks',
     'Cancel',
     'already exists',
     'needs parameters',
     'CI arguments not taken over',
     'There are no scripts (Tools, Scripts, Build, root) and no CI steps in %s that suit a task.',
     'All tasks found already exist.',
     'No project open: project tasks belong to a project or a project group.',
     'Created one project task in %s.',
     'Created %d project tasks in %s.',
     'Already exist and unchanged: %s',
     '%s cannot be read; nothing changed.',
     '%s is not valid JSON (position %d); nothing changed.',
     '%s does not start with a JSON object; nothing changed.',
     'In %s tasks is not a list; nothing changed.',
     '%s could not be written: %s',
     'Set up project tasks …',
     'Project tasks are off',
     'No task of the group check chosen: "before the build" has nothing to do.'));

{ TAtlasTaskSetupTexts }

class function TAtlasTaskSetupTexts.Text(AId: TAtlasTaskSetupTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTaskSetupTexts.Fmt(AId: TAtlasTaskSetupTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasTaskSetupTexts.FoundIn(const ALocations: TAtlasTaskLocations): string;
var
  mIndex: Integer;
  mList: TStringBuilder;
begin
  mList := TStringBuilder.Create;
  try
    for mIndex := 0 to High(ALocations) do
    begin
      if mIndex > 0 then
      begin
        mList.Append(Text(TAtlasTaskSetupTextId.FoundJoin));
      end;
      mList.AppendFormat('%s (%d)', [ALocations[mIndex].Name, ALocations[mIndex].Count]);
    end;
    Result := Fmt(TAtlasTaskSetupTextId.Found, [mList.ToString]);
  finally
    mList.Free;
  end;
end;

class function TAtlasTaskSetupTexts.CreateCaption(ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := Text(TAtlasTaskSetupTextId.CreateOne);
  end
  else
  begin
    Result := Fmt(TAtlasTaskSetupTextId.CreateMany, [ACount]);
  end;
end;

class function TAtlasTaskSetupTexts.TargetCaption(const ATarget: TAtlasTaskSetupTarget): string;
begin
  Result := Fmt(TAtlasTaskSetupTextId.TargetBeside, [ExtractFileName(ATarget.Beside)]);
end;

class function TAtlasTaskSetupTexts.Note(const ACandidate: TAtlasTaskCandidate; AIsNew: Boolean): string;
begin
  Result := '';
  if not AIsNew then
  begin
    Result := Text(TAtlasTaskSetupTextId.NoteExists);
  end
  else if ACandidate.Hint = TAtlasTaskCandidateHint.MandatoryParameters then
  begin
    Result := Text(TAtlasTaskSetupTextId.NoteMandatory);
  end
  else if ACandidate.Hint = TAtlasTaskCandidateHint.ArgumentsDropped then
  begin
    Result := Text(TAtlasTaskSetupTextId.NoteArgumentsDropped);
  end;
end;

class function TAtlasTaskSetupTexts.ForDialog(const ATargets: TAtlasTaskSetupTargets): TAtlasTaskSetupDialogTexts;
var
  mTarget: TAtlasTaskSetupTarget;
begin
  Result := Default(TAtlasTaskSetupDialogTexts);
  Result.ColumnCommand := Text(TAtlasTaskSetupTextId.ColumnCommand);
  Result.ColumnGroup := Text(TAtlasTaskSetupTextId.ColumnGroup);
  Result.ColumnMatcher := Text(TAtlasTaskSetupTextId.ColumnMatcher);
  Result.ColumnNote := Text(TAtlasTaskSetupTextId.ColumnNote);
  Result.GroupLabel := Text(TAtlasTaskSetupTextId.GroupLabel);
  Result.MatcherLabel := Text(TAtlasTaskSetupTextId.MatcherLabel);
  Result.TargetLabel := Text(TAtlasTaskSetupTextId.TargetLabel);
  Result.BeforeBuildWarn := Text(TAtlasTaskSetupTextId.BeforeBuildWarn);
  Result.NoGroupCheck := Text(TAtlasTaskSetupTextId.NoGroupCheck);
  Result.PreviewShow := Text(TAtlasTaskSetupTextId.PreviewShow);
  Result.PreviewHide := Text(TAtlasTaskSetupTextId.PreviewHide);
  Result.Cancel := Text(TAtlasTaskSetupTextId.Cancel);
  for mTarget in ATargets do
  begin
    Result.TargetCaptions := Result.TargetCaptions + [TargetCaption(mTarget)];
  end;
  Result.CreateCaption :=
    function(ACount: Integer): string
    begin
      Result := CreateCaption(ACount);
    end;
  Result.GroupName :=
    function(AGroup: TAtlasTaskGroup): string
    begin
      Result := TAtlasTaskSetupJson.GroupName(AGroup);
    end;
  Result.MatcherName :=
    function(AKind: TAtlasTaskMatcherKind): string
    begin
      Result := TAtlasTaskSetupJson.MatcherName(AKind);
    end;
  Result.Note :=
    function(const ACandidate: TAtlasTaskCandidate; AIsNew: Boolean): string
    begin
      Result := Note(ACandidate, AIsNew);
    end;
end;

class function TAtlasTaskSetupTexts.FailureLine(const AResult: TAtlasTaskSetupResult): string;
var
  mFile: string;
begin
  mFile := AResult.FileName;
  Result := '';
  if AResult.Unreadable then
  begin
    Result := Fmt(TAtlasTaskSetupTextId.FailedUnreadable, [mFile]);
    Exit;
  end;
  case AResult.JsonError of
    TAtlasTaskJsonError.Syntax:
      Result := Fmt(TAtlasTaskSetupTextId.FailedSyntax, [mFile, AResult.JsonPosition]);
    TAtlasTaskJsonError.NotAnObject:
      Result := Fmt(TAtlasTaskSetupTextId.FailedNotObject, [mFile]);
    TAtlasTaskJsonError.TasksNotAnArray:
      Result := Fmt(TAtlasTaskSetupTextId.FailedNotArray, [mFile]);
    TAtlasTaskJsonError.None:
      if not AResult.Succeeded then
      begin
        Result := Fmt(TAtlasTaskSetupTextId.FailedWrite, [mFile, AResult.FileError]);
      end;
  end;
end;

class function TAtlasTaskSetupTexts.ResultLine(const AResult: TAtlasTaskSetupResult): string;
var
  mFile: string;
  mText: string;
begin
  Result := FailureLine(AResult);
  if Result <> '' then
  begin
    Exit;
  end;
  mFile := AResult.FileName;
  Result := Text(TAtlasTaskSetupTextId.NothingNew);
  if Length(AResult.Written) = 1 then
  begin
    Result := Fmt(TAtlasTaskSetupTextId.DoneOne, [mFile]);
  end
  else if Length(AResult.Written) > 1 then
  begin
    Result := Fmt(TAtlasTaskSetupTextId.DoneMany, [Length(AResult.Written), mFile]);
  end;
  if Length(AResult.Skipped) > 0 then
  begin
    mText := string.Join(', ', AResult.Skipped);
    Result := Result + ' ' + Fmt(TAtlasTaskSetupTextId.Skipped, [mText]);
  end;
end;

end.
