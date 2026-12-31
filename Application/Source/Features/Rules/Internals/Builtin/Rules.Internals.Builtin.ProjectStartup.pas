/// <summary>Programmstart in der .dpr: Speichermanager zuerst und Anweisungen in der richtigen Reihenfolge.</summary>
/// <remarks>
/// Programmstart in der .dpr:
///   memory-manager-not-first (#3481)  Ein Speichermanager (FastMM4, FastMM5, ShareMem, SimpleShareMem, BorlndMM;
///       Option units) steht im uses der .dpr nicht an erster Stelle. Was vor ihm steht, hat in seiner
///       Initialisierung schon mit dem Standard-Speichermanager angelegt: Invalid pointer operation beim Beenden,
///       falsche Leckberichte, Abstürze über DLL-Grenzen. Programme und Bibliotheken; Einträge in inaktiven Zweigen
///       zählen nicht. Korrektur (sicher): an den Anfang verschieben.
///   application-startup-order (#3483)  Anweisungen im Hauptblock, die nur an bestimmter Stelle wirken (Option
///       cases): after-run (CreateForm nach Application.Run läuft erst beim Beenden), taskbar
///       (MainFormOnTaskbar nach dem ersten CreateForm wirkt aufs Hauptformular nicht mehr), style
///       (TStyleManager.TrySetStyle/SetStyle nach dem ersten CreateForm), datamodules-first (Vorgabe aus:
///       Datenmodul nach einem Formular erzeugt; Art aus dem Formular-Kommentar der .dpr). Nur VCL- und
///       FMX-Programme. Korrektur: die Zeile vor das erste CreateForm bzw. vor Run verschieben, wenn die Anweisung
///       allein auf ihrer Zeile steht. Application.Initialize prüft project-source-layout.
/// </remarks>
unit Rules.Internals.Builtin.ProjectStartup;

interface

uses
  Rules.Contract,
  Rules.Internals.Registry;

const
  cMemoryManagerNotFirstRuleId = 'memory-manager-not-first';
  cApplicationStartupOrderRuleId = 'application-startup-order';

type
  TMemoryManagerNotFirstRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  TApplicationStartupOrderRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet memory-manager-not-first und application-startup-order in ARegistry an.</summary>
procedure RegisterProjectStartupRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Projects.PackageReader,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.ProjectSourceLayout,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TStartupText = (ManagerTitle, ManagerNotFirst, ManagerFix, OrderTitle, AfterRun, Taskbar, Style, DataModuleLate,
    MoveBeforeRun, MoveBeforeCreate);

const
  cTexts: array[TStartupText] of TAtlasText = (
    (De: 'Speichermanager nicht als erste Unit der .dpr'; En: 'Memory manager is not the first unit of the .dpr'),
    (De: '%s muss die erste Unit im uses sein; %s legt vorher schon mit dem Standard-Speichermanager an.';
     En: '%s must be the first unit in uses; %s already allocates memory with the default manager.'),
    (De: '%s an den Anfang verschieben'; En: 'Move %s to the start'),
    (De: 'Reihenfolge beim Programmstart'; En: 'Order at program start'),
    (De: '%s steht nach Application.Run und wird erst beim Beenden erzeugt.';
     En: '%s comes after Application.Run and is only created when the program ends.'),
    (De: 'MainFormOnTaskbar wird erst nach dem Erzeugen des Hauptformulars gesetzt und wirkt darauf nicht mehr.';
     En: 'MainFormOnTaskbar is set after the main form was created and has no effect on it.'),
    (De: 'Der Stil wird erst nach dem ersten CreateForm gesetzt; schon erzeugte Formulare flackern.';
     En: 'The style is set after the first CreateForm; forms already created flicker.'),
    (De: 'Datenmodul %s wird nach dem Formular %s erzeugt.'; En: 'Data module %s is created after the form %s.'),
    (De: 'Vor Application.Run verschieben'; En: 'Move before Application.Run'),
    (De: 'Vor das erste Application.CreateForm verschieben'; En: 'Move before the first Application.CreateForm'));

{$SCOPEDENUMS OFF}

/// <summary>Vorgabe der Option units von memory-manager-not-first.</summary>
function DefaultManagers: TArray<string>;
begin
  Result := TArray<string>.Create('FastMM4', 'FastMM5', 'ShareMem', 'SimpleShareMem', 'BorlndMM');
end;

/// <summary>Ende eines uses-Eintrags: hinter Kommentar, Pfad oder Name.</summary>
function EntryEnd(const AEntry: TPackageEntry): TTextPosition;
begin
  Result := AEntry.Range.EndPos;
  if AEntry.Path <> '' then
  begin
    Result := AEntry.PathRange.EndPos;
  end;
  if AEntry.Form <> '' then
  begin
    Result := AEntry.FormRange.EndPos;
  end;
end;

{ TMemoryManagerNotFirstRule }

function TMemoryManagerNotFirstRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cMemoryManagerNotFirstRuleId, TRuleSeverity.Warning,
    cTexts[TStartupText.ManagerTitle].Text);
end;

procedure TMemoryManagerNotFirstRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mSource: TPackageSource;
  mActive: TArray<TPackageEntry>;
  mEntry: TPackageEntry;
  mManagers: TArray<string>;
  mIndex: Integer;
  mText, mInsert: string;
  mLines: TArray<string>;
  mFirst: TTextPosition;
begin
  mSource := TPackageReader.Read(AContext.Text);
  if not mSource.IsProgram then
  begin
    Exit;
  end;
  mActive := nil;
  for mEntry in mSource.Uses_ do
  begin
    if not TTextRange.AnyContains(AContext.InactiveRanges, mEntry.Range.StartPos) then
    begin
      mActive := mActive + [mEntry];
    end;
  end;
  mManagers := TRuleOptions.Strings(AContext.Options, 'units', DefaultManagers);
  if (Length(mActive) < 2) or MatchText(mActive[0].Name, mManagers) then
  begin
    Exit;
  end;
  for mIndex := 1 to High(mActive) do
  begin
    if not MatchText(mActive[mIndex].Name, mManagers) then
    begin
      Continue;
    end;
    mLines := TTextLines.SplitLines(AContext.Text);
    mText := TTextRange.Create(mActive[mIndex].Range.StartPos, EntryEnd(mActive[mIndex])).TextIn(mLines);
    mFirst := mActive[0].Range.StartPos;
    mInsert := mText + ', ';
    if mActive[1].Range.StartPos.Line > mActive[0].Range.StartPos.Line then
    begin
      mInsert := mText + ',' + TTextLines.LineBreakOf(AContext.Text) + Copy(mLines[mFirst.Line], 1, mFirst.Character);
    end;
    AReport.Add(mActive[mIndex].Range, cTexts[TStartupText.ManagerNotFirst].Fmt([mActive[mIndex].Name,
      mActive[0].Name]), [TRuleFix.Create(cTexts[TStartupText.ManagerFix].Fmt([mActive[mIndex].Name]),
      [TTextEdit.Create(TTextRange.Create(mFirst, mFirst), mInsert),
      TTextEdit.Create(TTextRange.Create(EntryEnd(mActive[mIndex - 1]), EntryEnd(mActive[mIndex])), '')], True)]);
    Exit;
  end;
end;

type
  /// <summary>Ein Lauf von application-startup-order über den Hauptblock.</summary>
  TStartupOrderCheck = record
    Context: TRuleContext;
    Report: IRuleReport;
    Code: TArray<TPascalToken>;
    Lines: TArray<string>;
    LineBreak: string;
    Cases: TArray<string>;
    Main: Integer;
    FirstCreate: Integer;
    Run: Integer;
    function Enabled(const ACase: string): Boolean;
    function IsWordAt(AIndex: Integer; const AWord: string): Boolean;
    function StatementEnd(AIndex: Integer): Integer;
    function StatementRange(AIndex: Integer): TTextRange;
    function MoveFix(const ATitle: string; AFrom, ABefore: Integer): TArray<TRuleFix>;
    procedure Scan;
    /// <summary>TStyleManager.TrySetStyle bzw. SetStyle ab AIndex (nicht qualifiziert)?</summary>
    function IsStyleCall(AIndex: Integer): Boolean;
    procedure CheckAt(AIndex: Integer);
    procedure CheckDataModules;
  end;

function TStartupOrderCheck.Enabled(const ACase: string): Boolean;
begin
  Result := IndexText(ACase, Cases) >= 0;
end;

function TStartupOrderCheck.IsWordAt(AIndex: Integer; const AWord: string): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(Code)) and
    (Code[AIndex].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and SameText(Code[AIndex].Text, AWord);
end;

/// <summary>Index des Semikolons bzw. end hinter der Anweisung ab AIndex.</summary>
function TStartupOrderCheck.StatementEnd(AIndex: Integer): Integer;
begin
  Result := AIndex;
  while (Result < High(Code)) and not Code[Result].IsSymbol(';') and not Code[Result + 1].IsKeyword('end') do
  begin
    Inc(Result);
  end;
end;

/// <summary>Von AIndex bis vor das Semikolon der Anweisung.</summary>
function TStartupOrderCheck.StatementRange(AIndex: Integer): TTextRange;
var
  mLast: Integer;
begin
  mLast := StatementEnd(AIndex);
  if Code[mLast].IsSymbol(';') and (mLast > AIndex) then
  begin
    Dec(mLast);
  end;
  Result := TTextRange.Create(Code[AIndex].StartPos, Code[mLast].EndPos);
end;

/// <summary>Zeile der Anweisung ab AFrom vor die Zeile des Tokens ABefore verschieben, wenn sie allein steht.</summary>
function TStartupOrderCheck.MoveFix(const ATitle: string; AFrom, ABefore: Integer): TArray<TRuleFix>;
var
  mLine, mTarget, mLast: Integer;
begin
  Result := nil;
  mLine := Code[AFrom].StartPos.Line;
  mLast := StatementEnd(AFrom);
  mTarget := Code[ABefore].StartPos.Line;
  if (Code[mLast].EndPos.Line <> mLine) or (mLine >= High(Lines)) or (mTarget = mLine) or
    (Trim(Copy(Lines[mLine], 1, Code[AFrom].StartPos.Character)) <> '') or
    (Trim(Copy(Lines[mLine], Code[mLast].EndPos.Character + 1, MaxInt)) <> '') then
  begin
    Exit;
  end;
  Result := [TRuleFix.Create(ATitle, [TTextEdit.Create(TTextRange.Create(mTarget, 0, mTarget, 0),
    Lines[mLine] + LineBreak), TTextEdit.Create(TTextRange.Create(mLine, 0, mLine + 1, 0), '')])];
end;

procedure TStartupOrderCheck.Scan;
var
  mIndex: Integer;
begin
  FirstCreate := -1;
  Run := -1;
  for mIndex := Main to High(Code) do
  begin
    if (FirstCreate < 0) and IsApplicationCall(Code, mIndex, 'CreateForm') then
    begin
      FirstCreate := mIndex;
    end;
    if (Run < 0) and IsApplicationCall(Code, mIndex, 'Run') then
    begin
      Run := mIndex;
    end;
  end;
end;

function TStartupOrderCheck.IsStyleCall(AIndex: Integer): Boolean;
begin
  Result := IsWordAt(AIndex, 'TStyleManager') and (AIndex + 2 <= High(Code)) and Code[AIndex + 1].IsSymbol('.') and
    (IsWordAt(AIndex + 2, 'TrySetStyle') or IsWordAt(AIndex + 2, 'SetStyle')) and
    ((AIndex = 0) or not Code[AIndex - 1].IsSymbol('.'));
end;

procedure TStartupOrderCheck.CheckAt(AIndex: Integer);
var
  mRange: TTextRange;
begin
  mRange := StatementRange(AIndex);
  if (Run >= 0) and (AIndex > Run) and Enabled('after-run') and IsApplicationCall(Code, AIndex, 'CreateForm') then
  begin
    Report.Add(mRange, cTexts[TStartupText.AfterRun].Fmt([Code[AIndex + 6].Text]),
      MoveFix(cTexts[TStartupText.MoveBeforeRun].Text, AIndex, Run));
  end;
  if (FirstCreate < 0) or (AIndex < FirstCreate) then
  begin
    Exit;
  end;
  if Enabled('taskbar') and IsApplicationCall(Code, AIndex, 'MainFormOnTaskbar') then
  begin
    Report.Add(mRange, cTexts[TStartupText.Taskbar].Text,
      MoveFix(cTexts[TStartupText.MoveBeforeCreate].Text, AIndex, FirstCreate));
  end
  else if Enabled('style') and IsStyleCall(AIndex) then
  begin
    Report.Add(mRange, cTexts[TStartupText.Style].Text,
      MoveFix(cTexts[TStartupText.MoveBeforeCreate].Text, AIndex, FirstCreate));
  end;
end;

/// <summary>Datenmodule (Formular-Kommentar mit Klasse, nicht TFrame) nach dem ersten Formular ohne Klasse.</summary>
procedure TStartupOrderCheck.CheckDataModules;
var
  mEntries: TArray<TPackageEntry>;
  mEntry: TPackageEntry;
  mIndex: Integer;
  mFirstForm: string;
  mIsModule, mIsForm: Boolean;
begin
  mEntries := TPackageReader.Read(Context.Text).Uses_;
  mFirstForm := '';
  for mIndex := Main to High(Code) - 6 do
  begin
    if not IsApplicationCall(Code, mIndex, 'CreateForm') then
    begin
      Continue;
    end;
    mIsModule := False;
    mIsForm := False;
    for mEntry in mEntries do
    begin
      if SameText(mEntry.Form, Code[mIndex + 6].Text) then
      begin
        mIsModule := (mEntry.FormClass <> '') and not SameText(mEntry.FormClass, 'TFrame');
        mIsForm := mEntry.FormClass = '';
      end;
    end;
    if mIsForm and (mFirstForm = '') then
    begin
      mFirstForm := Code[mIndex + 6].Text;
    end
    else if mIsModule and (mFirstForm <> '') then
    begin
      Report.Add(StatementRange(mIndex),
        cTexts[TStartupText.DataModuleLate].Fmt([Code[mIndex + 6].Text, mFirstForm]),
        MoveFix(cTexts[TStartupText.MoveBeforeCreate].Text, mIndex, FirstCreate));
    end;
  end;
end;

{ TApplicationStartupOrderRule }

function TApplicationStartupOrderRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cApplicationStartupOrderRuleId, TRuleSeverity.Warning,
    cTexts[TStartupText.OrderTitle].Text);
end;

/// <summary>Vorgabe der Option cases (datamodules-first ist aus).</summary>
function DefaultCases: TArray<string>;
begin
  Result := TArray<string>.Create('after-run', 'taskbar', 'style');
end;

procedure TApplicationStartupOrderRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TStartupOrderCheck;
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  if (AContext.Tree = nil) or not SameText(ExtractFileExt(AContext.FileName), '.dpr') then
  begin
    Exit;
  end;
  mTokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if not IsProgramOrLibrary(mTokens) then
  begin
    Exit;
  end;
  mCheck := Default(TStartupOrderCheck);
  mCheck.Context := AContext;
  mCheck.Report := AReport;
  mCheck.Code := CodeTokens(mTokens);
  mCheck.Main := MainBegin(mCheck.Code);
  if (mCheck.Main < 0) or not IsFormsApplication(TPascalUses.References(mTokens), mCheck.Code) then
  begin
    Exit;
  end;
  mCheck.LineBreak := TTextLines.LineBreakOf(AContext.Text);
  mCheck.Lines := AContext.Text.Split([mCheck.LineBreak]);
  mCheck.Cases := TRuleOptions.Strings(AContext.Options, 'cases', DefaultCases);
  mCheck.Scan;
  for mIndex := mCheck.Main + 1 to High(mCheck.Code) do
  begin
    if (mIndex = 0) or mCheck.Code[mIndex - 1].IsSymbol(';') or mCheck.Code[mIndex - 1].IsKeyword('begin') then
    begin
      mCheck.CheckAt(mIndex);
    end;
  end;
  if mCheck.Enabled('datamodules-first') then
  begin
    mCheck.CheckDataModules;
  end;
end;

procedure RegisterProjectStartupRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TMemoryManagerNotFirstRule.Create);
  ARegistry.Register(TApplicationStartupOrderRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.ProjectStartup', cTexts);

end.
