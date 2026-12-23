/// <summary>Zeilen des Abschnitts „Build-Ereignisse“ in der Sprache der Oberfläche.</summary>
/// <remarks>
/// Abschnitt „Build-Ereignisse“ der Build-Pipeline (#3950) in der Sprache der Oberfläche, ohne Open Tools API:
/// Kopfzeile mit Zahl der Befunde, je Ereignis Befehl und Befunde, dazu die Quelle der Befehle. Die Ausgabe ins
/// Meldungsfenster liegt in der Shell.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.BuildEventsTexts;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.BuildEvents;

type
  /// <summary>Texte des Abschnitts „Build-Ereignisse“.</summary>
  TAtlasBuildEventsTexts = class
  public
    /// <summary>Kopfzeile: „Build-Ereignisse: Kasse.dproj (Release, Win64): 2 Befunde“.</summary>
    class function Headline(const AInput: TAtlasBuildEventsInput; AFindings: Integer): string; static;
    /// <summary>Zeilen eines Ereignisses: Titel mit Befehl (mehrere Befehle darunter mit ihrer Zeile), dann je Befund
    /// eine Zeile mit „!“; ohne Befehl ein Strich.</summary>
    class function RowLines(const ARow: TAtlasBuildEventRow): TArray<string>; static;
    /// <summary>Letzte Zeile: Kommen die gezeigten Befehle aus den Build-Ereignissen der IDE, aus den Projektoptionen
    /// oder aus beiden? Ein Eintrag der IDE ohne Befehl zählt nicht, gezeigt wird dann die Projektoption.</summary>
    class function Source(const AInput: TAtlasBuildEventsInput): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.BuildEvents,
  Atlas.Text.Uris,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
{$SCOPEDENUMS ON}
  TBuildEventsTextId = (Headline, None, One, Many, KeepsGoing, Path, Unchecked, Configuration, SourceIde,
    SourceMixed, SourceOptions);
{$SCOPEDENUMS OFF}

const
  /// <summary>Titel der Ereignisse in der Reihenfolge von TBuildEventScan.cEvents.</summary>
  cTitles: array[TAtlasLanguage, 0..2] of string = (
    ('Pre-Build', 'Pre-Link', 'Post-Build'),
    ('Pre-build', 'Pre-link', 'Post-build'));
  cTexts: array[TAtlasLanguage, TBuildEventsTextId] of string = (
    ('Build-Ereignisse: %s (%s, %s): %s',
     'keine Befunde',
     '1 Befund',
     '%d Befunde',
     '(ein Fehler bricht den Build nicht ab)',
     'absoluter Pfad %s außerhalb des Projektordners',
     'Fehler von %s in Zeile %d wird nicht geprüft',
     'steht nur in %s, fehlt in %s',
     'Quelle: Build-Ereignisse der IDE',
     'Quelle: Build-Ereignisse der IDE, wo sie keinen Befehl liefert, die Projektoptionen',
     'Quelle: Projektoptionen (die IDE liefert die Build-Ereignisse hier nicht selbst)'),
    ('Build events: %s (%s, %s): %s',
     'no findings',
     '1 finding',
     '%d findings',
     '(an error does not stop the build)',
     'absolute path %s outside the project folder',
     'errors of %s in line %d are not checked',
     'set only in %s, missing in %s',
     'Source: build events of the IDE',
     'Source: build events of the IDE, project options where it provides no command',
     'Source: project options (the IDE does not provide the build events itself here)'));
  /// <summary>Einzug einer Ereigniszeile und der Zeilen darunter, Strich für „kein Befehl“.</summary>
  cIndent = '  ';
  cSubIndent = '    ';
  cNoCommand = '–';

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function LocalText(AId: TBuildEventsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

/// <summary>Titel des Ereignisses AName; unbekannte Namen bleiben stehen.</summary>
function TitleOf(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := AName;
  for mIndex := Low(TBuildEventScan.cEvents) to High(TBuildEventScan.cEvents) do
  begin
    if SameText(TBuildEventScan.cEvents[mIndex], AName) then
    begin
      Result := cTitles[TAtlasStrings.Language, mIndex];
    end;
  end;
end;

/// <summary>Befehle von ACommand mit ihrer Zeile im Ereignis („3: copy a b“), ohne Leerzeilen.</summary>
function NumberedCommands(const ACommand: string): TArray<string>;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mLines := StringReplace(ACommand, #13, '', [rfReplaceAll]).Split([#10]);
  for mIndex := 0 to High(mLines) do
  begin
    if Trim(mLines[mIndex]) <> '' then
    begin
      Result := Result + [cSubIndent + IntToStr(mIndex + 1) + ': ' + Trim(mLines[mIndex])];
    end;
  end;
end;

/// <summary>Kurzer Text eines Befunds der Prüfung buildEvents.</summary>
function FindingText(const AFinding: TAtlasReleaseFinding): string;
begin
  case AFinding.Issue of
    TAtlasReleaseIssue.BuildEventPath:
      Result := Format(LocalText(TBuildEventsTextId.Path), [AFinding.Value]);
    TAtlasReleaseIssue.BuildEventUnchecked:
      Result := Format(LocalText(TBuildEventsTextId.Unchecked), [AFinding.Value, AFinding.Line]);
  else
    Result := Format(LocalText(TBuildEventsTextId.Configuration), [AFinding.Value, AFinding.Detail]);
  end;
end;

/// <summary>Titel mit Hinweis, wenn ein Fehler den Build nicht abbricht.</summary>
function RowTitle(const AEvent: TAtlasReleaseBuildEvent): string;
begin
  Result := cIndent + TitleOf(AEvent.Name);
  if AEvent.IgnoresExitCode and (Trim(AEvent.Command) <> '') then
  begin
    Result := Result + ' ' + LocalText(TBuildEventsTextId.KeepsGoing);
  end;
  Result := Result + ':';
end;

/// <summary>Zeigt der Abschnitt bei einem Ereignis die Projektoption, weil die IDE keinen Befehl liefert?</summary>
function OptionsFill(const AInput: TAtlasBuildEventsInput): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(AInput.Events) do
  begin
    Result := Result or ((Trim(AInput.Events[mIndex].Command) <> '') and ((mIndex > High(AInput.IdeEvents)) or
      (Trim(AInput.IdeEvents[mIndex].Command) = '')));
  end;
end;

/// <summary>Liefert die IDE zu einem Ereignis einen Befehl?</summary>
function IdeProvides(const AInput: TAtlasBuildEventsInput): Boolean;
var
  mEvent: TAtlasReleaseBuildEvent;
begin
  Result := False;
  for mEvent in AInput.IdeEvents do
  begin
    Result := Result or (Trim(mEvent.Command) <> '');
  end;
end;

{ TAtlasBuildEventsTexts }

class function TAtlasBuildEventsTexts.Headline(const AInput: TAtlasBuildEventsInput; AFindings: Integer): string;
var
  mCount: string;
begin
  case AFindings of
    0:
      mCount := LocalText(TBuildEventsTextId.None);
    1:
      mCount := LocalText(TBuildEventsTextId.One);
  else
    mCount := Format(LocalText(TBuildEventsTextId.Many), [AFindings]);
  end;
  Result := Format(LocalText(TBuildEventsTextId.Headline), [TTextUris.FileNameOf(AInput.Project),
    AInput.Configuration, AInput.Platform, mCount]);
end;

class function TAtlasBuildEventsTexts.RowLines(const ARow: TAtlasBuildEventRow): TArray<string>;
var
  mCommand, mTitle: string;
  mFinding: TAtlasReleaseFinding;
begin
  mCommand := TrimRight(ARow.Event.Command);
  mTitle := RowTitle(ARow.Event);
  if Trim(mCommand) = '' then
  begin
    Result := [mTitle + ' ' + cNoCommand];
  end
  else if Pos(#10, mCommand) = 0 then
  begin
    Result := [mTitle + ' ' + Trim(mCommand)];
  end
  else
  begin
    Result := [mTitle];
    Result := Result + NumberedCommands(mCommand);
  end;
  for mFinding in ARow.Findings do
  begin
    Result := Result + [cSubIndent + '! ' + FindingText(mFinding)];
  end;
end;

class function TAtlasBuildEventsTexts.Source(const AInput: TAtlasBuildEventsInput): string;
var
  mId: TBuildEventsTextId;
begin
  mId := TBuildEventsTextId.SourceIde;
  if (AInput.IdeEvents = nil) or (OptionsFill(AInput) and not IdeProvides(AInput)) then
  begin
    mId := TBuildEventsTextId.SourceOptions;
  end
  else if OptionsFill(AInput) then
  begin
    mId := TBuildEventsTextId.SourceMixed;
  end;
  Result := cIndent + LocalText(mId);
end;

end.
