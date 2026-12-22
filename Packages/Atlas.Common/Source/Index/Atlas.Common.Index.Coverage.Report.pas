/// <summary>Bericht zu den Index-Lücken (#2993) als Markdown und JSON für get_index_coverage und
/// --index-coverage.</summary>
/// <remarks>
/// Bericht zu den Index-Lücken (#2993) für get_index_coverage und --index-coverage.
///
/// Markdown: Überschrift mit der Zahl der Lücken, die Regeln, die deshalb schweigen, die Lücken als Tabelle (nach
/// Zahl der einbindenden Units), darunter die Units, die nur in inaktiven {$IFDEF}-Zweigen stehen, Hinweise zur
/// wahrscheinlichen Ursache und der Stand des Namensindex der Bibliothek (#4020).
///
/// JSON (Format 1):
///   {"format": 1, "units": 1234, "generation": 7, "building": false, "missing": 2, "gapCount": 3,
///    "rules": [{"id": "unresolved-identifier", "partial": false}],
///    "hints": ["noRuntimeSources"],
///    "libraryNames": {"state": "ready", "units": 9214, "names": 412000},
///    "gaps": [{"unit": "Vcl.Foo", "reason": "notOnPaths", "detail": "", "line": 0, "users": 14, "projectUsers": 3,
///              "examples": [{"unit": "Main", "section": "interface"}]}]}
/// reason: notOnPaths, compiledOnly, excluded, parseError, inactiveBranch, building; section: interface,
/// implementation, inactive; hints: noRuntimeSources, libraryPathsOff; libraryNames.state: off, covered, pending,
/// ready (libraryNames fehlt ohne Angabe).</remarks>
unit Atlas.Common.Index.Coverage.Report;

interface

uses
  Atlas.Common.Index.Gaps,
  Atlas.Common.Index.Coverage;

type
  TIndexCoverageReport = class
  public const
    cFormat = 1;
    /// <summary>Höchstzahl der Zeilen in der Tabelle, wenn der Aufrufer nichts vorgibt.</summary>
    cDefaultLimit = 50;
  public
    /// <summary>Markdown-Bericht; ALimit = Höchstzahl der Lücken (0 = cDefaultLimit, kleiner als 0 = alle).</summary>
    class function Markdown(const AResult: TIndexCoverage; ALimit: Integer = 0): string; static;
    /// <summary>Daten wie im Kopf der Unit.</summary>
    class function Json(const AResult: TIndexCoverage; ALimit: Integer = 0): string; static;
    /// <summary>Kennung des Grundes im JSON ("notOnPaths").</summary>
    class function ReasonName(AReason: TIndexGapReason): string; static;
    /// <summary>Kennung des Abschnitts im JSON ("interface").</summary>
    class function SectionName(ASection: TIndexUsesSection): string; static;
    /// <summary>Grund in Worten, in der Sprache des Prozesses ("nur kompiliert (.dcu), ohne Quelltext").</summary>
    class function ReasonText(const AGap: TIndexGap): string; static;
    /// <summary>Ein Satz für den Hinweis unter den Befunden einer Unit (get_diagnostics, check_code); '' ohne Lücken.
    /// </summary>
    class function NoteText(const ANote: TIndexCoverageNote): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TIndexCoverageText = (Heading, HeadingNone, HeadingBuilding, QuietRules, PartialRules, GapUnit, GapReason, GapUsers,
    GapExamples, InactiveHeading, More, ReasonNotOnPaths, ReasonCompiledOnly, ReasonExcluded, ReasonParseError,
    ReasonParseErrorUnreadable, ReasonInactive, ReasonBuilding, HintNoRuntime, HintLibraryOff, UsersWithProject,
    SectionInterface, SectionImplementation, SectionInactive, Note, NoteProject, NamesOff, NamesCovered, NamesPending,
    NamesReady);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TIndexCoverageText] of TAtlasText = (
    (De: 'Index-Lücken: %d fehlende Units (Index mit %d Units)';
     En: 'Index gaps: %d missing units (index of %d units)'),
    (De: 'Index-Lücken: keine (Index mit %d Units)'; En: 'Index gaps: none (index of %d units)'),
    (De: 'Der Index wird noch aufgebaut; die Liste kann sich ändern.';
     En: 'The index is still being built; the list can change.'),
    (De: 'Diese Regeln schweigen für Units, die eine fehlende Unit einbinden: %s';
     En: 'These rules stay quiet for units that use a missing unit: %s'),
    (De: 'Diese Regeln prüfen dann nur teilweise: %s'; En: 'These rules then check only in part: %s'),
    (De: 'Unit'; En: 'Unit'),
    (De: 'Grund'; En: 'Reason'),
    (De: 'Eingebunden von'; En: 'Used by'),
    (De: 'Beispiele'; En: 'Examples'),
    (De: 'Nur in inaktiven {$IFDEF}-Zweigen (keine Folgen für die Regeln)';
     En: 'Only in inactive {$IFDEF} branches (no consequences for the rules)'),
    (De: '… %d weitere'; En: '… %d more'),
    (De: 'auf keinem Such- oder Bibliothekspfad gefunden'; En: 'not found on any search or library path'),
    (De: 'nur kompiliert (%s) vorhanden, ohne Quelltext'; En: 'only available compiled (%s), no source'),
    (De: 'durch index.exclude ausgeschlossen (%s)'; En: 'excluded by index.exclude (%s)'),
    (De: 'mit Parserfehler gelesen (Zeile %d)'; En: 'read with a parser error (line %d)'),
    (De: 'Datei nicht lesbar'; En: 'file not readable'),
    (De: 'nur in einem inaktiven {$IFDEF}-Zweig eingebunden'; En: 'only used in an inactive {$IFDEF} branch'),
    (De: 'der Index wird noch aufgebaut'; En: 'the index is still being built'),
    (De: 'Hinweis: Der Index enthält die Quelltexte der Laufzeitbibliothek nicht (System fehlt). Ohne sie kennen ' +
      'viele Regeln die Standardtypen nicht; der Bibliothekspfad der Delphi-Installation muss auf die ' +
      'Quelltexte (source\rtl) zeigen.';
     En: 'Hint: The index does not contain the sources of the runtime library (System is missing). Without them ' +
      'many rules do not know the standard types; the library path of the Delphi installation must point to ' +
      'the sources (source\rtl).'),
    (De: 'Hinweis: index.libraryPaths ist aus; Bibliotheks-Units kommen nur über uses in den Index. Einschalten ' +
      'oder den Ordner in die Suchpfade des Projekts aufnehmen.';
     En: 'Hint: index.libraryPaths is off; library units reach the index only via uses. Turn it on or add the ' +
      'folder to the search paths of the project.'),
    (De: '%d (davon %d Projekt-Units)'; En: '%d (%d of them project units)'),
    (De: 'interface'; En: 'interface'),
    (De: 'implementation'; En: 'implementation'),
    (De: 'inaktiver Zweig'; En: 'inactive branch'),
    (De: 'Im Index fehlen %d Units, die diese Unit einbindet; %d Prüfregeln prüfen deshalb nur teilweise ' +
      '(get_index_coverage).';
     En: '%d units this unit uses are missing in the index; %d rules therefore check only in part ' +
      '(get_index_coverage).'),
    (De: 'Im Index fehlen %d Units, die Units des Projekts einbinden; %d Prüfregeln prüfen deshalb dort nur ' +
      'teilweise (get_index_coverage).';
     En: '%d units that units of the project use are missing in the index; %d rules therefore check only in ' +
      'part there (get_index_coverage).'),
    (De: 'Namensindex der Bibliothek: index.libraryNames ist aus.';
     En: 'Library name index: index.libraryNames is off.'),
    (De: 'Namensindex der Bibliothek: entfällt, index.libraryPaths indiziert die Bibliothek ganz.';
     En: 'Library name index: not needed, index.libraryPaths indexes the whole library.'),
    (De: 'Namensindex der Bibliothek: noch nicht aufgebaut.'; En: 'Library name index: not built yet.'),
    (De: 'Namensindex der Bibliothek: %d Namen aus %d Units, nur für Vorschläge mit uses-Eintrag; die Regeln sehen ' +
      'ihn nicht.';
     En: 'Library name index: %d names from %d units, only for suggestions with a uses entry; the rules do not ' +
      'see it.'));

  cReasonNames: array[TIndexGapReason] of string = ('notOnPaths', 'compiledOnly', 'excluded', 'parseError',
    'inactiveBranch', 'building');
  cSectionNames: array[TIndexUsesSection] of string = ('interface', 'implementation', 'inactive');
  cHintNames: array[TIndexCoverageHint] of string = ('noRuntimeSources', 'libraryPathsOff');
  cStateNames: array[TLibraryNameState] of string = ('', 'off', 'covered', 'pending', 'ready');

function Limited(ACount, ALimit: Integer): Integer;
begin
  Result := ALimit;
  if ALimit = 0 then
  begin
    Result := TIndexCoverageReport.cDefaultLimit;
  end;
  if (Result < 0) or (Result > ACount) then
  begin
    Result := ACount;
  end;
end;

function SectionText(ASection: TIndexUsesSection): string;
const
  cSections: array[TIndexUsesSection] of TIndexCoverageText = (TIndexCoverageText.SectionInterface,
    TIndexCoverageText.SectionImplementation, TIndexCoverageText.SectionInactive);
begin
  Result := cTexts[cSections[ASection]].Text;
end;

function RuleList(const ARules: TArray<TIndexDependentRule>; APartial: Boolean): string;
var
  mRule: TIndexDependentRule;
begin
  Result := '';
  for mRule in ARules do
  begin
    if mRule.Partial = APartial then
    begin
      if Result <> '' then
      begin
        Result := Result + ', ';
      end;
      Result := Result + '`' + mRule.Id + '`';
    end;
  end;
end;

function ExamplesText(const AItem: TIndexCoverageItem): string;
var
  mUser: TIndexGapUser;
begin
  Result := '';
  for mUser in AItem.Examples do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + Format('`%s` (%s)', [mUser.UnitName, SectionText(mUser.Section)]);
  end;
  if AItem.Users > Length(AItem.Examples) then
  begin
    Result := Result + ', ' + Format(cTexts[TIndexCoverageText.More].Text, [AItem.Users - Length(AItem.Examples)]);
  end;
end;

function UsersText(const AItem: TIndexCoverageItem): string;
begin
  Result := IntToStr(AItem.Users);
  if AItem.ProjectUsers > 0 then
  begin
    Result := cTexts[TIndexCoverageText.UsersWithProject].Fmt([AItem.Users, AItem.ProjectUsers]);
  end;
end;

function GapTable(const AItems: TArray<TIndexCoverageItem>; AInactive: Boolean; ALimit: Integer): string;
var
  mItem: TIndexCoverageItem;
  mRows, mShown, mRest: Integer;
begin
  Result := '';
  mRows := 0;
  for mItem in AItems do
  begin
    if (mItem.Gap.Reason = TIndexGapReason.InactiveBranch) = AInactive then
    begin
      Inc(mRows);
    end;
  end;
  if mRows = 0 then
  begin
    Exit;
  end;
  Result := Format('| %s | %s | %s | %s |', [cTexts[TIndexCoverageText.GapUnit].Text,
    cTexts[TIndexCoverageText.GapReason].Text, cTexts[TIndexCoverageText.GapUsers].Text,
    cTexts[TIndexCoverageText.GapExamples].Text]) + sLineBreak + '|---|---|---:|---|' + sLineBreak;
  mShown := 0;
  for mItem in AItems do
  begin
    if ((mItem.Gap.Reason = TIndexGapReason.InactiveBranch) = AInactive) and (mShown < Limited(mRows, ALimit)) then
    begin
      Result := Result + Format('| `%s` | %s | %s | %s |', [mItem.Gap.UnitName,
        TIndexCoverageReport.ReasonText(mItem.Gap), UsersText(mItem), ExamplesText(mItem)]) + sLineBreak;
      Inc(mShown);
    end;
  end;
  mRest := mRows - mShown;
  if mRest > 0 then
  begin
    Result := Result + sLineBreak + Format(cTexts[TIndexCoverageText.More].Text, [mRest]) + sLineBreak;
  end;
end;

function Heading(const AResult: TIndexCoverage): string;
begin
  if AResult.Missing = 0 then
  begin
    Exit(Format(cTexts[TIndexCoverageText.HeadingNone].Text, [AResult.UnitCount]));
  end;
  Result := Format(cTexts[TIndexCoverageText.Heading].Text, [AResult.Missing, AResult.UnitCount]);
end;

function HintLines(const AResult: TIndexCoverage): string;
begin
  Result := '';
  if TIndexCoverageHint.NoRuntimeSources in AResult.Hints then
  begin
    Result := Result + cTexts[TIndexCoverageText.HintNoRuntime].Text + sLineBreak + sLineBreak;
  end;
  if TIndexCoverageHint.LibraryPathsOff in AResult.Hints then
  begin
    Result := Result + cTexts[TIndexCoverageText.HintLibraryOff].Text + sLineBreak + sLineBreak;
  end;
end;

/// <summary>Zeile zum Namensindex der Bibliothek; '' ohne Angabe.</summary>
function LibraryNamesLine(const AStage: TLibraryNameStage): string;
begin
  case AStage.State of
    TLibraryNameState.Off:
      Result := cTexts[TIndexCoverageText.NamesOff].Text;
    TLibraryNameState.Covered:
      Result := cTexts[TIndexCoverageText.NamesCovered].Text;
    TLibraryNameState.Pending:
      Result := cTexts[TIndexCoverageText.NamesPending].Text;
    TLibraryNameState.Ready:
      Result := cTexts[TIndexCoverageText.NamesReady].Fmt([AStage.Names, AStage.Units]);
  else
    Result := '';
  end;
end;

class function TIndexCoverageReport.ReasonName(AReason: TIndexGapReason): string;
begin
  Result := cReasonNames[AReason];
end;

class function TIndexCoverageReport.SectionName(ASection: TIndexUsesSection): string;
begin
  Result := cSectionNames[ASection];
end;

class function TIndexCoverageReport.ReasonText(const AGap: TIndexGap): string;
begin
  case AGap.Reason of
    TIndexGapReason.NotOnPaths:
      Result := cTexts[TIndexCoverageText.ReasonNotOnPaths].Text;
    TIndexGapReason.CompiledOnly:
      Result := cTexts[TIndexCoverageText.ReasonCompiledOnly].Fmt([AGap.Detail]);
    TIndexGapReason.Excluded:
      Result := cTexts[TIndexCoverageText.ReasonExcluded].Fmt([AGap.Detail]);
    TIndexGapReason.ParseError:
      if AGap.Line > 0 then
      begin
        Result := cTexts[TIndexCoverageText.ReasonParseError].Fmt([AGap.Line]);
      end
      else
      begin
        Result := cTexts[TIndexCoverageText.ReasonParseErrorUnreadable].Text;
      end;
    TIndexGapReason.InactiveBranch:
      Result := cTexts[TIndexCoverageText.ReasonInactive].Text;
  else
    Result := cTexts[TIndexCoverageText.ReasonBuilding].Text;
  end;
end;

class function TIndexCoverageReport.NoteText(const ANote: TIndexCoverageNote): string;
begin
  Result := '';
  if ANote.Any then
  begin
    if ANote.WholeProject then
    begin
      Result := cTexts[TIndexCoverageText.NoteProject].Fmt([ANote.MissingUnits, ANote.Rules]);
    end
    else
    begin
      Result := cTexts[TIndexCoverageText.Note].Fmt([ANote.MissingUnits, ANote.Rules]);
    end;
  end;
end;

class function TIndexCoverageReport.Markdown(const AResult: TIndexCoverage; ALimit: Integer): string;
var
  mQuiet, mPartial, mTable, mInactive: string;
begin
  Result := '# ' + Heading(AResult) + sLineBreak + sLineBreak;
  if AResult.Building then
  begin
    Result := Result + cTexts[TIndexCoverageText.HeadingBuilding].Text + sLineBreak + sLineBreak;
  end;
  mQuiet := RuleList(AResult.Rules, False);
  mPartial := RuleList(AResult.Rules, True);
  if mQuiet <> '' then
  begin
    Result := Result + Format(cTexts[TIndexCoverageText.QuietRules].Text, [mQuiet]) + sLineBreak + sLineBreak;
  end;
  if mPartial <> '' then
  begin
    Result := Result + Format(cTexts[TIndexCoverageText.PartialRules].Text, [mPartial]) + sLineBreak + sLineBreak;
  end;
  mTable := GapTable(AResult.Items, False, ALimit);
  if mTable <> '' then
  begin
    Result := Result + mTable + sLineBreak;
  end;
  mInactive := GapTable(AResult.Items, True, ALimit);
  if mInactive <> '' then
  begin
    Result := Result + '## ' + cTexts[TIndexCoverageText.InactiveHeading].Text + sLineBreak + sLineBreak +
      mInactive + sLineBreak;
  end;
  Result := Result + HintLines(AResult) + LibraryNamesLine(AResult.LibraryNames);
  Result := TrimRight(Result) + sLineBreak;
end;

function RulesJson(const ARules: TArray<TIndexDependentRule>): TJSONArray;
var
  mRule: TIndexDependentRule;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mRule in ARules do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('id', mRule.Id);
    mItem.AddPair('partial', TJSONBool.Create(mRule.Partial));
  end;
end;

function HintsJson(AHints: TIndexCoverageHints): TJSONArray;
var
  mHint: TIndexCoverageHint;
begin
  Result := TJSONArray.Create;
  for mHint := Low(TIndexCoverageHint) to High(TIndexCoverageHint) do
  begin
    if mHint in AHints then
    begin
      Result.Add(cHintNames[mHint]);
    end;
  end;
end;

/// <summary>Stand des Namensindex der Bibliothek als JSON.</summary>
function LibraryNamesJson(const AStage: TLibraryNameStage): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('state', cStateNames[AStage.State]);
  Result.AddPair('units', TJSONNumber.Create(AStage.Units));
  Result.AddPair('names', TJSONNumber.Create(AStage.Names));
end;

function ExamplesJson(const AExamples: TArray<TIndexGapUser>): TJSONArray;
var
  mUser: TIndexGapUser;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mUser in AExamples do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('unit', mUser.UnitName);
    mItem.AddPair('section', TIndexCoverageReport.SectionName(mUser.Section));
  end;
end;

function GapsJson(const AItems: TArray<TIndexCoverageItem>; ALimit: Integer): TJSONArray;
var
  mIndex: Integer;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mIndex := 0 to Limited(Length(AItems), ALimit) - 1 do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('unit', AItems[mIndex].Gap.UnitName);
    mItem.AddPair('reason', TIndexCoverageReport.ReasonName(AItems[mIndex].Gap.Reason));
    mItem.AddPair('detail', AItems[mIndex].Gap.Detail);
    mItem.AddPair('line', TJSONNumber.Create(AItems[mIndex].Gap.Line));
    mItem.AddPair('users', TJSONNumber.Create(AItems[mIndex].Users));
    mItem.AddPair('projectUsers', TJSONNumber.Create(AItems[mIndex].ProjectUsers));
    mItem.AddPair('examples', ExamplesJson(AItems[mIndex].Examples));
  end;
end;

class function TIndexCoverageReport.Json(const AResult: TIndexCoverage; ALimit: Integer): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('units', TJSONNumber.Create(AResult.UnitCount));
    mRoot.AddPair('generation', TJSONNumber.Create(AResult.Generation));
    mRoot.AddPair('building', TJSONBool.Create(AResult.Building));
    mRoot.AddPair('missing', TJSONNumber.Create(AResult.Missing));
    mRoot.AddPair('gapCount', TJSONNumber.Create(Length(AResult.Items)));
    mRoot.AddPair('rules', RulesJson(AResult.Rules));
    mRoot.AddPair('hints', HintsJson(AResult.Hints));
    if AResult.LibraryNames.State <> TLibraryNameState.Unknown then
    begin
      mRoot.AddPair('libraryNames', LibraryNamesJson(AResult.LibraryNames));
    end;
    mRoot.AddPair('gaps', GapsJson(AResult.Items, ALimit));
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Index.Coverage.Report', cTexts);

end.
