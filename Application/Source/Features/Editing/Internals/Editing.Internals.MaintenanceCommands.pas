/// <summary>Schnellbefehle für Pflege wie /sortuses.</summary>
/// <remarks>
/// Schnellbefehle für Pflege (#297) im Rahmen aus #293:
///   /sortuses             uses-Listen der Unit sortieren (doppelte entfernen), per Vorgabe nach
///                         Herkunft gegliedert (#2794, sortUsesOrder, usesGroupStyle); mit Index
///                         auch ungenutzte Units streichen, solche mit initialization
///                         und die aus usesKeep bleiben (#284, sortUsesRemoveUnused)
///   /cleanuses            nur ungenutzte Units streichen, Reihenfolge bleibt (#297)
///   /ignore regel [Grund] // lsp-ignore: regel -- Grund für die Zeile darunter; nur
///                         Regeln, die dort treffen, sonst ein Hinweis
///   /todo [-oName] [-cKat] Text
///                         // TODO -oName -cKat : Text im Format der IDE-TODO-Liste;
///                         Name aus todoOwner bzw. git config user.name, Kategorie aus
///                         todoCategory
///   /doc                  XML-Doc-Gerüst für die Routine darunter
///   /log                  Protokollzeile mit Unit- und Routinennamen (slashCommands.logCall, #304)
///
/// SortUsesEdits sortiert für das Formatieren (format.sortUses) wie /sortuses, streicht aber nie.</remarks>
unit Editing.Internals.MaintenanceCommands;

interface

uses
  Atlas.Common.Documents.Contract,
  Editing.Contract;

/// <summary>Hinweis, wenn /cleanuses keinen Index hat.</summary>
function CleanUsesNoIndexHint: string;
/// <summary>Hinweis, wenn /ignore eine Regel nennt, die in der Zeile darunter nichts meldet.</summary>
function IgnoreNoHitHint: string;

/// <summary>uses-Listen von AContext.Text sortieren wie /sortuses (Reihenfolge, Gruppen, Kommentar-Abschnitte,
/// doppelte Einträge), ohne ungenutzte zu streichen. False, wenn nichts zu ändern ist.</summary>
function SortUsesEdits(const AContext: TSlashContext; out AEdits: TArray<TTextEdit>): Boolean;

/// <summary>Trägt die Pflegebefehle über ARegister ein.</summary>
procedure RegisterMaintenanceCommands(const ARegister: TSlashRegister);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesGroups,
  Atlas.Common.Semantics.UsesActions,
  Editing.Internals.GitUser,
  Editing.Internals.ClassCommands,
  Editing.Internals.CommandSource,
  Atlas.Text.Chars,
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMaintenanceCommandsText = (ExpectedIsIgnoreRuleReason, BelowIgnoreThereIsNo, ExpectedIsTodoText,
    DocOnlyAppliesAboveA, LogOnlyAppliesInThe, SuppressARuleForThe, TODOCommentForTheIDE, TodoCheckErrorCase,
    XMLDocSkeletonForThe, LogLineWithUnitAnd, SortUsesLists, StrikeUnusedUsesOrderStays, CleanusesNeedsTheIndexOf,
    RuleReportsNothingInThe);

const
  cTexts: array[TMaintenanceCommandsText] of TAtlasText = (
    (De: 'Erwartet wird /ignore regel [Begründung]'; En: 'Expected is /ignore rule [reason]'),
    (De: 'Unter /ignore steht keine Zeile, die unterdrückt werden kann';
     En: 'Below /ignore there is no line that can be suppressed'),
    (De: 'Erwartet wird /todo Text'; En: 'Expected is /todo Text'),
    (De: '/doc gilt nur über einer Routine'; En: '/doc only applies above a routine'),
    (De: '/log gilt nur im Rumpf einer Routine'; En: '/log only applies in the body of a routine'),
    (De: 'Prüfregel für die Zeile darunter unterdrücken'; En: 'Suppress a rule for the line below'),
    (De: 'TODO-Kommentar für die IDE-TODO-Liste'; En: 'TODO comment for the IDE to-do list'),
    (De: '/todo Fehlerfall prüfen'; En: '/todo Check error case'),
    (De: 'XML-Doc-Gerüst für die Routine darunter'; En: 'XML doc skeleton for the routine below'),
    (De: 'Protokollzeile mit Unit- und Routinennamen'; En: 'Log line with unit and routine name'),
    (De: 'uses-Listen sortieren'; En: 'Sort uses lists'),
    (De: 'Ungenutzte uses streichen, Reihenfolge bleibt'; En: 'Strike unused uses, order stays'),
    (De: '/cleanuses braucht den Index des Projekts'; En: '/cleanuses needs the index of the project'),
    (De: 'Regel %s meldet in der Zeile darunter nichts'; En: 'Rule %s reports nothing in the line below'));

{$SCOPEDENUMS OFF}

function CleanUsesNoIndexHint: string;
begin
  Result := cTexts[TMaintenanceCommandsText.CleanusesNeedsTheIndexOf].Text;
end;

function IgnoreNoHitHint: string;
begin
  Result := cTexts[TMaintenanceCommandsText.RuleReportsNothingInThe].Text;
end;

{ /sortuses }

/// <summary>Nutzung der uses aus dem Baum der Befehlsquelle; ohne ResolveTree über den Text (übersetzt neu).
/// </summary>
function SourceResolution(const AUses: TUsesContext; ASource: TCommandSource; const AText: string): TUsesResolution;
begin
  if Assigned(AUses.ResolveTree) then
  begin
    Result := AUses.ResolveTree(TSyntaxTree.HandleOf(ASource.Tree), nil);
  end
  else
  begin
    Result := AUses.Resolution(AText, nil);
  end;
end;

/// <summary>Ungenutzte Units laut Index (#284) und Namensauflösung (#1925) in AText (Text von ASource); nil ohne
/// Host, Index oder bei abgeschalteter Einstellung.</summary>
function UnusedUnitsOf(const AContext: TSlashContext; ASource: TCommandSource; const AText: string;
  const ATokens: TArray<TPascalToken>): TArray<string>;
var
  mUses_: TUsesContext;
begin
  Result := nil;
  if (AContext.Host = nil) or
    SameText(AContext.Host.Setting(AContext.Uri, TSlashSettings.cSortUsesRemoveUnused), 'false') then
  begin
    Exit;
  end;
  if AContext.Host.UsesContext(AContext.Uri, mUses_) and Assigned(mUses_.Info) then
  begin
    Result := TUsesActions.UnusedUnits(ATokens, mUses_.Info, mUses_.Keep, SourceResolution(mUses_, ASource, AText));
  end;
end;

function SlashSetting(const AContext: TSlashContext; const AName: string): string;
begin
  Result := '';
  if AContext.Host <> nil then
  begin
    Result := AContext.Host.Setting(AContext.Uri, AName);
  end;
end;

/// <summary>Index des Hosts für die Datei; False ohne Host oder Index.</summary>
function UsesContextOf(const AContext: TSlashContext; out AUses: TUsesContext): Boolean;
begin
  AUses := Default(TUsesContext);
  Result := (AContext.Host <> nil) and AContext.Host.UsesContext(AContext.Uri, AUses);
end;

/// <summary>Gruppe nach Fundort aus dem Index AUses, ohne Index nach Namespace (#2794).</summary>
function GroupFuncOf(const AUses: TUsesContext): TUsesGroupFunc;
begin
  if Assigned(AUses.GroupOf) then
  begin
    Result := AUses.GroupOf;
    Exit;
  end;
  Result :=
    function(const AUnitName: string): TUsesGroup
    begin
      Result := TUsesGroups.OfName(AUnitName);
    end;
end;

/// <summary>Sortieren nach sortUsesOrder: origin (Vorgabe), alphabetic oder namespace.</summary>
function SortUsesOptions(const AContext: TSlashContext): TUsesRewrite;
var
  mOrder: string;
  mUses_: TUsesContext;
begin
  Result := Default(TUsesRewrite);
  Result.Dedupe := True;
  Result.Sort := True;
  UsesContextOf(AContext, mUses_);
  // Gleichnamige Deklarationen: Sortieren ändert nicht, aus welcher Unit ein Bezeichner kommt (#3445).
  Result.DeclaredOf := TUsesActions.DeclaredNames(mUses_.Info, mUses_.Namespaces);
  mOrder := SlashSetting(AContext, TSlashSettings.cSortUsesOrder);
  if SameText(mOrder, 'namespace') then
  begin
    Result.ByNamespace := True;
  end
  else if not SameText(mOrder, 'alphabetic') then
  begin
    Result.GroupOf := GroupFuncOf(mUses_);
    Result.GroupStyle := TUsesGroups.StyleOf(SlashSetting(AContext, TSlashSettings.cUsesGroupStyle));
    Result.MaxLineLength := StrToIntDef(SlashSetting(AContext, TSlashSettings.cMaxLineLength), 0);
  end;
end;

function ExecuteSortUses(const AContext: TSlashContext; out AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
var
  mSource: TCommandSource;
  mText: string;
  mTokens: TArray<TPascalToken>;
  mOptions: TUsesRewrite;
  mEdits: TArray<TTextEdit>;
begin
  AEdits := nil;
  if TConflictGuard.Blocks(AContext.Text, AReason) then
  begin
    Exit(False);
  end;
  mSource := TCommandSource.Create(AContext);
  try
    mText := mSource.Text;
    mTokens := TPascalLexer.Tokenize(mText);
    // Sortieren, doppelte und ungenutzte streichen in einem Durchgang.
    mOptions := SortUsesOptions(AContext);
    mOptions.Drop := UnusedUnitsOf(AContext, mSource, mText, mTokens);
    if not TPascalUsesEdits.Rewrite(mTokens, mText, mOptions, mSource.LineBreak, mEdits) then
    begin
      mEdits := nil;
    end;
    AEdits := mEdits + [mSource.RemoveCommand];
    Result := True;
  finally
    mSource.Free;
  end;
end;

function SortUsesEdits(const AContext: TSlashContext; out AEdits: TArray<TTextEdit>): Boolean;
begin
  AEdits := nil;
  Result := TPascalUsesEdits.Rewrite(TPascalLexer.Tokenize(AContext.Text), AContext.Text, SortUsesOptions(AContext),
    TTextLines.LineBreakOf(AContext.Text), AEdits);
  if not Result then
  begin
    AEdits := nil;
  end;
end;

{ /cleanuses }

function ExecuteCleanUses(const AContext: TSlashContext; out AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
var
  mSource: TCommandSource;
  mText: string;
  mTokens: TArray<TPascalToken>;
  mUses_: TUsesContext;
  mEdits: TArray<TTextEdit>;
begin
  AEdits := nil;
  if (AContext.Host = nil) or not AContext.Host.UsesContext(AContext.Uri, mUses_) or not Assigned(mUses_.Info) then
  begin
    Exit(Fail(CleanUsesNoIndexHint, AReason));
  end;
  if TConflictGuard.Blocks(AContext.Text, AReason) then
  begin
    Exit(False);
  end;
  mSource := TCommandSource.Create(AContext);
  try
    mText := mSource.Text;
    mTokens := TPascalLexer.Tokenize(mText);
    // Nur streichen, nicht sortieren: Die gewählte Reihenfolge bleibt.
    if not TUsesActions.RemoveUnits(mTokens, mText, TUsesActions.UnusedUnits(mTokens, mUses_.Info, mUses_.Keep,
      SourceResolution(mUses_, mSource, mText)), mSource.LineBreak, mEdits) then
    begin
      mEdits := nil;
    end;
    AEdits := mEdits + [mSource.RemoveCommand];
    Result := True;
  finally
    mSource.Free;
  end;
end;

{ /ignore }

function IsRuleId(const AId: string): Boolean;
begin
  Result := (AId <> '') and (TTextChars.RunEnd(AId, 1, ['a'..'z', 'A'..'Z', '0'..'9', '-', '_', '*']) > Length(AId));
end;

function ExecuteIgnore(const AContext: TSlashContext; out AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
var
  mSource: TCommandSource;
  mId, mReason, mComment: string;
  mSpace: Integer;
  mIds: TArray<string>;
begin
  AEdits := nil;
  mSpace := Pos(' ', AContext.Arguments);
  if mSpace = 0 then
  begin
    mSpace := Length(AContext.Arguments) + 1;
  end;
  mId := LowerCase(Copy(AContext.Arguments, 1, mSpace - 1));
  mReason := Trim(Copy(AContext.Arguments, mSpace + 1, MaxInt));
  if not IsRuleId(mId) then
  begin
    Exit(Fail(cTexts[TMaintenanceCommandsText.ExpectedIsIgnoreRuleReason].Text, AReason));
  end;
  mSource := TCommandSource.Create(AContext);
  try
    if (mSource.Line >= High(mSource.Lines)) or (Trim(mSource.Lines[mSource.Line + 1]) = '') then
    begin
      Exit(Fail(cTexts[TMaintenanceCommandsText.BelowIgnoreThereIsNo].Text, AReason));
    end;
    // Nur Regeln, die dort treffen; Muster mit * prüfen wir nicht.
    if (AContext.Host <> nil) and (Pos('*', mId) = 0) and
      AContext.Host.RuleIdsAt(AContext.Uri, mSource.Text, mSource.Line + 1, mIds) and not MatchText(mId, mIds) then
    begin
      Exit(Fail(Format(IgnoreNoHitHint, [mId]), AReason));
    end;
    mComment := '// lsp-ignore: ' + mId;
    if mReason <> '' then
    begin
      mComment := mComment + ' -- ' + mReason;
    end;
    AEdits := [mSource.ReplaceWithIndentedLines([mComment])];
    Result := True;
  finally
    mSource.Free;
  end;
end;

{ /todo }

/// <summary>Name für -o ohne Angabe: Einstellung todoOwner, git config user.name, dann der Anmeldename.</summary>
function DefaultOwner(const AContext: TSlashContext): string;
var
  mHost: ISlashHost;
  mFolder: string;
begin
  mHost := AContext.Host;
  Result := Trim(mHost.Setting(AContext.Uri, TSlashSettings.cTodoOwner));
  if Result <> '' then
  begin
    Exit;
  end;
  mFolder := '';
  if AContext.Uri <> '' then
  begin
    mFolder := ExtractFileDir(TDocumentUris.ToPath(AContext.Uri));
  end;
  Result := TGitUser.NameFor(mFolder, TGitUser.HomeFolder,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := mHost.ReadFile(AFileName, AText);
    end);
  if Result = '' then
  begin
    Result := GetEnvironmentVariable('USERNAME');
  end;
  if Result = '' then
  begin
    Result := GetEnvironmentVariable('USER');
  end;
end;

/// <summary>Zerlegt führende -oName und -cKat; AText ist der Rest. -o ohne Namen nimmt den Standardnamen,
/// -c ohne Kategorie lässt die Kategorie weg (AHasCategory).</summary>
procedure SplitTodo(const AArguments: string; out AOwner, ACategory, AText: string; out AHasCategory: Boolean);
var
  mRest, mWord: string;
  mSpace: Integer;
begin
  AOwner := '';
  ACategory := '';
  AHasCategory := False;
  mRest := Trim(AArguments);
  while (Length(mRest) >= 2) and (mRest[1] = '-') and CharInSet(mRest[2], ['o', 'O', 'c', 'C']) do
  begin
    mSpace := Pos(' ', mRest);
    if mSpace = 0 then
    begin
      mSpace := Length(mRest) + 1;
    end;
    mWord := Copy(mRest, 3, mSpace - 3);
    if CharInSet(mRest[2], ['o', 'O']) then
    begin
      AOwner := mWord;
    end
    else
    begin
      ACategory := mWord;
      AHasCategory := True;
    end;
    mRest := Trim(Copy(mRest, mSpace + 1, MaxInt));
  end;
  AText := mRest;
end;

function ExecuteTodo(const AContext: TSlashContext; out AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
var
  mSource: TCommandSource;
  mOwner, mCategory, mText, mComment: string;
  mHasCategory: Boolean;
begin
  AEdits := nil;
  SplitTodo(AContext.Arguments, mOwner, mCategory, mText, mHasCategory);
  if mText = '' then
  begin
    Exit(Fail(cTexts[TMaintenanceCommandsText.ExpectedIsTodoText].Text, AReason));
  end;
  // Ohne Host (Prüfung stehen gebliebener Zeilen) nur die Angaben aus der Zeile.
  if AContext.Host <> nil then
  begin
    if mOwner = '' then
    begin
      mOwner := DefaultOwner(AContext);
    end;
    if not mHasCategory then
    begin
      mCategory := Trim(AContext.Host.Setting(AContext.Uri, TSlashSettings.cTodoCategory));
    end;
  end;
  mComment := '// TODO';
  if mOwner <> '' then
  begin
    mComment := mComment + ' -o' + mOwner;
  end;
  if mCategory <> '' then
  begin
    mComment := mComment + ' -c' + mCategory;
  end;
  mComment := mComment + ' : ' + mText;
  mSource := TCommandSource.Create(AContext);
  try
    AEdits := [mSource.ReplaceWithIndentedLines([mComment])];
    Result := True;
  finally
    mSource.Free;
  end;
end;

{ /doc }

function IsRoutineStart(const ALine: string): Boolean;
var
  mLine: string;
begin
  mLine := LowerCase(Trim(ALine));
  if StartsStr('class ', mLine) then
  begin
    mLine := Trim(Copy(mLine, 7, MaxInt));
  end;
  Result := StartsStr('procedure ', mLine) or StartsStr('function ', mLine) or StartsStr('constructor ', mLine) or
    StartsStr('destructor ', mLine) or StartsStr('operator ', mLine);
end;

/// <summary>Signatur des Routinenkopfs ab Zeile AFirst; der Kopf kann über mehrere Zeilen gehen.</summary>
function RoutineSignatureFrom(const ALines: TArray<string>; const AFirst: Integer): string;
var
  mDeclaration: string;
  mIndex: Integer;
begin
  mDeclaration := '';
  for mIndex := AFirst to High(ALines) do
  begin
    mDeclaration := mDeclaration + ' ' + ALines[mIndex];
    if Pos(';', ALines[mIndex]) > 0 then
    begin
      Result := RoutineSignature(mDeclaration);
      if (Pos('(', Result) = 0) or (Pos(')', Result) > 0) then
      begin
        Exit;
      end;
    end;
  end;
  Result := RoutineSignature(mDeclaration);
end;

/// <summary>XML-Dokumentation mit summary, je Parameter param und bei Funktionen returns.</summary>
function DocCommentLines(const ASignature: string): TArray<string>;
var
  mName: string;
begin
  Result := ['/// <summary></summary>'];
  for mName in ParameterNames(ASignature).Split([', ']) do
  begin
    if mName <> '' then
    begin
      Result := Result + [Format('/// <param name="%s"></param>', [mName])];
    end;
  end;
  if StartsText('function ', ASignature) or StartsText('class function ', ASignature) then
  begin
    Result := Result + ['/// <returns></returns>'];
  end;
end;

function ExecuteDoc(const AContext: TSlashContext; out AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
var
  mSource: TCommandSource;
  mNext: Integer;
begin
  AEdits := nil;
  mSource := TCommandSource.Create(AContext);
  try
    mNext := mSource.Line + 1;
    while (mNext <= High(mSource.Lines)) and (Trim(mSource.Lines[mNext]) = '') do
    begin
      Inc(mNext);
    end;
    if (mNext > High(mSource.Lines)) or not IsRoutineStart(mSource.Lines[mNext]) then
    begin
      Exit(Fail(cTexts[TMaintenanceCommandsText.DocOnlyAppliesAboveA].Text, AReason));
    end;
    AEdits := [mSource.ReplaceWithIndentedLines(DocCommentLines(RoutineSignatureFrom(mSource.Lines, mNext)))];
    Result := True;
  finally
    mSource.Free;
  end;
end;

{ /log }

function ExecuteLog(const AContext: TSlashContext; out AEdits: TArray<TTextEdit>; out AReason: string): Boolean;
var
  mSource: TCommandSource;
  mRoutine: TSyntaxNode;
  mName: string;
begin
  AEdits := nil;
  mSource := TCommandSource.Create(AContext);
  try
    mRoutine := mSource.RoutineAt;
    if mRoutine = nil then
    begin
      Exit(Fail(cTexts[TMaintenanceCommandsText.LogOnlyAppliesInThe].Text, AReason));
    end;
    mName := mRoutine.Name;
    if mSource.Tree.Root.Name <> '' then
    begin
      mName := mSource.Tree.Root.Name + '.' + mName;
    end;
    if AContext.Arguments <> '' then
    begin
      mName := mName + ': ' + AContext.Arguments;
    end;
    AEdits := [mSource.ReplaceWithIndentedLines([LogStatement(AContext, QuotedStr(mName))])];
    Result := True;
  finally
    mSource.Free;
  end;
end;

procedure RegisterMaintenanceCommands(const ARegister: TSlashRegister);
begin
  ARegister(TSlashCommand.Create('sortuses', cTexts[TMaintenanceCommandsText.SortUsesLists].Text, '/sortuses',
      ExecuteSortUses));
  ARegister(TSlashCommand.Create('cleanuses', cTexts[TMaintenanceCommandsText.StrikeUnusedUsesOrderStays].Text,
      '/cleanuses', ExecuteCleanUses));
  ARegister(TSlashCommand.Create('ignore', cTexts[TMaintenanceCommandsText.SuppressARuleForThe].Text,
      '/ignore unused-local Absicht', ExecuteIgnore));
  ARegister(TSlashCommand.Create('todo', cTexts[TMaintenanceCommandsText.TODOCommentForTheIDE].Text,
      cTexts[TMaintenanceCommandsText.TodoCheckErrorCase].Text, ExecuteTodo));
  ARegister(TSlashCommand.Create('doc', cTexts[TMaintenanceCommandsText.XMLDocSkeletonForThe].Text, '/doc',
      ExecuteDoc));
  ARegister(TSlashCommand.Create('log', cTexts[TMaintenanceCommandsText.LogLineWithUnitAnd].Text, '/log', ExecuteLog));
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.MaintenanceCommands', cTexts);

end.
