/// <summary>„Unit aufteilen“ über das Protokoll: Code-Aktion auf der Zeile unit, wenn die Unit zu lang ist.</summary>
/// <remarks>
/// „Unit aufteilen“ über das Protokoll (#2154, Stufe 2):
///   - Code-Aktion „Unit aufteilen …“ auf der Zeile unit, wenn die Unit länger ist als die Grenze der Längenmetrik
///     (metric-unit-length) und refactoring.splitUnit an ist. Sie trägt den Client-Befehl atlas.splitUnit [uri];
///     das Plugin öffnet das Fenster.
///   - Befehl atlas.server.splitUnit [uri, {"groups"}]: ohne groups der Vorschlag (TUnitSplitter.Propose), mit
///     groups ([{"unit", "members"}]) die Zuordnung des Benutzers durchgerechnet (Evaluate); Antwort wie split_unit
///     im JSON-Format (Atlas.Common.Architecture.UnitSplit.Report).
///   - Befehl atlas.server.splitUnit.apply [uri, {"groups"}]: {"edit": WorkspaceEdit, "files": [URI der neuen
///     Units], "warnings"}. Die Ausgangsunit wird umgeschrieben, die neuen Units entstehen neben ihr und kommen in
///     .dpr bzw. .dpk und .dproj; Units des Projekts, die die Ausgangsunit einbinden und einen gewanderten Namen
///     verwenden, binden die neuen Units ein. Companions (#3851): andere Projektdateien und Listen führen die neuen
///     Units nach der Zeile der Ausgangsunit, bei anderen Dateien, die sie nennen, steht ein Hinweis.
/// Die Logik liegt in Atlas.Common.Architecture.UnitSplit (Gruppen), .Writer (Texte) und .Clients (uses).</remarks>
unit Editing.Internals.SplitUnit.Protocol;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Architecture.UnitSplit,
  Atlas.Common.Semantics.References;

type
  /// <summary>Gibt es die Datei (auf der Platte oder als offenes Dokument)?</summary>
  TSplitUnitExists = reference to function(const AFileName: string): Boolean;

  TSplitUnitContext = record
    Index: ISymbolIndex;
    /// <summary>Projekt der Datei; ohne Projekt werden die Units nur angelegt.</summary>
    HasProject: Boolean;
    Project: TProjectInfo;
    /// <summary>Dateien des Projekts, deren uses nachgezogen werden.</summary>
    Files: TArray<string>;
    /// <summary>Weitere Dateien, die die Ausgangsunit nennen können (andere Projektdateien, Listen, Doku). Projekt-
    /// und Listendateien bekommen Zeilen für die neuen Units, bei den übrigen steht ein Hinweis (#3851).</summary>
    Companions: TArray<string>;
    /// <summary>Datei der Testunit der Ausgangsunit (Name.Tests); '' ohne. Sie nennt danach alle neuen Units in
    /// uses, damit die Regel unit-without-test hält (#3851).</summary>
    TestUnit: string;
    ReadText: TReferenceReadText;
    Exists: TSplitUnitExists;
  end;

  TSplitUnitProtocol = class
  public const
    cClientCommand = 'atlas.splitUnit';
    cAnalyzeCommand = 'atlas.server.splitUnit';
    cApplyCommand = 'atlas.server.splitUnit.apply';
    cKind = 'refactor.move';
  public
    /// <summary>Gruppen aus {"groups": [{"unit", "members"}]}; nil ohne.</summary>
    class function ReadGroups(const AOptions: TJSONValue): TArray<TUnitSplitPlanGroup>; static;
    /// <summary>Vorschlag (ohne AGroups) bzw. durchgerechnete Zuordnung für die Unit in ATree.</summary>
    class function Proposal(ATree: TSyntaxTree; const AFileName: string; AMaxLines: Integer;
      const AGroups: TArray<TUnitSplitPlanGroup>): TUnitSplitProposal; static;
    /// <summary>Antwort von atlas.server.splitUnit. Der Aufrufer übernimmt das Objekt.</summary>
    class function Analyze(ATree: TSyntaxTree; const AFileName: string; AMaxLines: Integer;
      const AGroups: TArray<TUnitSplitPlanGroup>): TJSONObject; static;
    /// <summary>Die Code-Aktion an APosition (Zeile unit), wenn die Unit länger als AMaxLines ist; sonst nil. Ob die
    /// Funktion eingeschaltet ist, prüft der Aufrufer. Der Aufrufer übernimmt die Objekte.</summary>
    class function Actions(ATree: TSyntaxTree; const AUri: string; const APosition: TTextPosition;
      AMaxLines: Integer): TArray<TJSONObject>; static;
    /// <summary>{"edit", "files", "warnings"}; EJsonRpcError, wenn sich die Unit so nicht teilen lässt oder eine
    /// neue Unit schon existiert. Der Aufrufer übernimmt das Objekt.</summary>
    class function Execute(ATree: TSyntaxTree; const AFileName, AText: string; AMaxLines: Integer;
      const AGroups: TArray<TUnitSplitPlanGroup>; const AContext: TSplitUnitContext): TJSONObject; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.Text.Names,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Architecture.UnitSplit.Report,
  Atlas.Common.Architecture.UnitSplit.Writer,
  Atlas.Common.Architecture.UnitSplit.Clients,
  Atlas.Common.Architecture.UnitSplit.Companions,
  Editing.Internals.WorkspaceChanges,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TSplitUnitProtocolText = (SplitUnit, SplitUnitAction, AlreadyExists, IsAlreadyInTheProject, MemberVisibility,
    CompanionMention, InheritedUses);

const
  cTexts: array[TSplitUnitProtocolText] of TAtlasText = (
    (De: 'Unit aufteilen: '; En: 'Split unit: '),
    (De: 'Unit aufteilen (%d Codezeilen, Grenze %d) …'; En: 'Split unit (%d code lines, limit %d) …'),
    (De: '%s gibt es schon'; En: '%s already exists'),
    (De: '%s steht schon im Projekt'; En: '%s is already in the project'),
    (De: 'Eine andere Gruppe greift auf private oder geschützte Mitglieder zu (%s): Sie müssen danach öffentlich ' +
    'werden, sonst übersetzt die Unit nicht.';
    En: 'Another group accesses private or protected members (%s): they have to become public afterwards, ' +
    'otherwise the unit does not compile.'),
    (De: '%s nennt %s %d-mal: von Hand prüfen, ob die neuen Units dort auch stehen sollen.';
    En: '%s mentions %s %d times: check by hand whether the new units belong there too.'),
    (De: 'Die neuen Units übernehmen die uses der Ausgangsunit; nicht gebrauchte entfernt unused-uses ' +
    '(fix_findings bzw. Code-Aktion).';
    En: 'The new units inherit the uses of the original unit; unused-uses removes the ones they do not need ' +
    '(fix_findings or code action).'));

{$SCOPEDENUMS OFF}

function Failed(const AMessage: string): EJsonRpcError;
begin
  Result := EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed,
    cTexts[TSplitUnitProtocolText.SplitUnit].Text + AMessage);
end;

function IsSource(const AFileName: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AFileName), ['.pas', '.dpr', '.dpk']);
end;

/// <summary>Deklariert die Unit den Bezeichner? Über den Index; eine unbekannte Unit gilt als ja.</summary>
function IndexDeclares(const AIndex: ISymbolIndex): TUnitSplitDeclares;
begin
  Result :=
    function(const AUnitName, AIdentifier: string): Boolean
    var
      mUnit: TUnitIndex;
      mLocation: TSymbolLocation;
    begin
      if (AIndex = nil) or not AIndex.FindUnit(AUnitName, mUnit) then
      begin
        Exit(True);
      end;
      for mLocation in AIndex.FindSymbols(AIdentifier) do
      begin
        if SameText(mLocation.UnitName, mUnit.UnitName) then
        begin
          Exit(True);
        end;
      end;
      Result := False;
    end;
end;

{ TSplitUnitProtocol }

class function TSplitUnitProtocol.ReadGroups(const AOptions: TJSONValue): TArray<TUnitSplitPlanGroup>;
var
  mGroups: TJSONArray;
  mItem: TJSONValue;
  mGroup: TUnitSplitPlanGroup;
  mMembers: TJSONArray;
  mMember: TJSONValue;
begin
  Result := nil;
  if not (AOptions is TJSONObject) or not TJSONObject(AOptions).TryGetValue<TJSONArray>('groups', mGroups) then
  begin
    Exit;
  end;
  for mItem in mGroups do
  begin
    if not (mItem is TJSONObject) then
    begin
      Continue;
    end;
    mGroup := Default(TUnitSplitPlanGroup);
    TJSONObject(mItem).TryGetValue<string>('unit', mGroup.UnitName);
    if TJSONObject(mItem).TryGetValue<TJSONArray>('members', mMembers) then
    begin
      for mMember in mMembers do
      begin
        mGroup.Members := mGroup.Members + [mMember.Value];
      end;
    end;
    Result := Result + [mGroup];
  end;
end;

class function TSplitUnitProtocol.Proposal(ATree: TSyntaxTree; const AFileName: string; AMaxLines: Integer;
  const AGroups: TArray<TUnitSplitPlanGroup>): TUnitSplitProposal;
begin
  if Length(AGroups) = 0 then
  begin
    Result := TUnitSplitter.Propose(ATree, TTextNames.UnitNameOf(AFileName), AMaxLines);
  end
  else
  begin
    Result := TUnitSplitter.Evaluate(ATree, TTextNames.UnitNameOf(AFileName), AMaxLines, AGroups);
  end;
end;

class function TSplitUnitProtocol.Analyze(ATree: TSyntaxTree; const AFileName: string; AMaxLines: Integer;
  const AGroups: TArray<TUnitSplitPlanGroup>): TJSONObject;
begin
  Result := TUnitSplitReport.JsonObject(Proposal(ATree, AFileName, AMaxLines, AGroups));
end;

class function TSplitUnitProtocol.Actions(ATree: TSyntaxTree; const AUri: string; const APosition: TTextPosition;
  AMaxLines: Integer): TArray<TJSONObject>;
var
  mTokens: TArray<TPascalToken>;
  mFirst, mLines: Integer;
  mTitle: string;
  mArguments: TJSONArray;
  mCommand, mAction: TJSONObject;
begin
  Result := nil;
  mTokens := ATree.Tokens;
  mFirst := ATree.FirstTokenFrom(0);
  while (mFirst >= 0) and (mFirst <= High(mTokens)) and
    (mTokens[mFirst].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) do
  begin
    Inc(mFirst);
  end;
  if (mFirst < 0) or (mFirst > High(mTokens)) or not mTokens[mFirst].IsKeyword('unit') or
    (mTokens[mFirst].StartPos.Line <> APosition.Line) then
  begin
    Exit;
  end;
  mLines := ATree.UnitCodeLines;
  if (AMaxLines < 1) or (mLines <= AMaxLines) then
  begin
    Exit;
  end;
  mTitle := cTexts[TSplitUnitProtocolText.SplitUnitAction].Fmt([mLines, AMaxLines]);
  mArguments := TJSONArray.Create;
  mArguments.Add(AUri);
  mCommand := TJSONObject.Create;
  mCommand.AddPair('title', mTitle);
  mCommand.AddPair('command', cClientCommand);
  mCommand.AddPair('arguments', mArguments);
  mAction := TJSONObject.Create;
  mAction.AddPair('title', mTitle);
  mAction.AddPair('kind', cKind);
  mAction.AddPair('command', mCommand);
  Result := [mAction];
end;

/// <summary>EJsonRpcError, wenn es die Datei ANewFile oder die Unit AUnitName im Projekt schon gibt.</summary>
procedure CheckNewUnit(const AContext: TSplitUnitContext; const AUnitName, ANewFile: string);
var
  mItem: TProjectUnit;
begin
  if Assigned(AContext.Exists) and AContext.Exists(ANewFile) then
  begin
    raise Failed(cTexts[TSplitUnitProtocolText.AlreadyExists].Fmt([ExtractFileName(ANewFile)]));
  end;
  if not AContext.HasProject then
  begin
    Exit;
  end;
  for mItem in AContext.Project.Units do
  begin
    if SameText(mItem.Name, AUnitName) then
    begin
      raise Failed(cTexts[TSplitUnitProtocolText.IsAlreadyInTheProject].Fmt([AUnitName]));
    end;
  end;
end;

/// <summary>CheckNewUnit für jede neue Unit in ADirectory.</summary>
procedure CheckNewUnits(const AContext: TSplitUnitContext; const ADirectory: string;
  const AFiles: TArray<TUnitSplitFile>);
var
  mFile: TUnitSplitFile;
begin
  for mFile in AFiles do
  begin
    if not mFile.Keeps then
    begin
      CheckNewUnit(AContext, mFile.UnitName, TProjectPaths.Combine(ADirectory, mFile.UnitName + '.pas'));
    end;
  end;
end;

/// <summary>uses der Units, die die Ausgangsunit einbinden.</summary>
procedure AddClientEdits(AChanges: TWorkspaceChanges; const AContext: TSplitUnitContext; const AFileName,
  AUnitName: string; const AFiles: TArray<TUnitSplitFile>);
var
  mFile, mText: string;
  mEdits: TArray<TTextEdit>;
begin
  if not Assigned(AContext.ReadText) then
  begin
    Exit;
  end;
  for mFile in AContext.Files do
  begin
    if TPathKeys.Same(mFile, AFileName) or not IsSource(mFile) or not AContext.ReadText(mFile, mText) or
      not ContainsText(mText, AUnitName) then
    begin
      Continue;
    end;
    if TUnitSplitClients.Edits(TPascalLexer.Tokenize(mText), AUnitName, AFiles, TTextLines.LineBreakOf(mText),
      mEdits) then
    begin
      AChanges.Add(mFile, mEdits);
    end;
  end;
end;

/// <summary>Hinweis, dass die neuen Units die uses der Ausgangsunit übernehmen.</summary>
procedure WarnInheritedUses(AChanges: TWorkspaceChanges; const ANewUris: TArray<string>);
begin
  if Length(ANewUris) > 0 then
  begin
    AChanges.Warn(cTexts[TSplitUnitProtocolText.InheritedUses].Text);
  end;
end;

/// <summary>Die Testunit der Ausgangsunit bindet alle neuen Units ein.</summary>
procedure AddTestUnitEdits(AChanges: TWorkspaceChanges; const AContext: TSplitUnitContext; const AUnitName: string;
  const AFiles: TArray<TUnitSplitFile>);
var
  mText: string;
  mEdits: TArray<TTextEdit>;
begin
  if (AContext.TestUnit = '') or not Assigned(AContext.ReadText) or not AContext.ReadText(AContext.TestUnit, mText) then
  begin
    Exit;
  end;
  if TUnitSplitClients.EditsAll(TPascalLexer.Tokenize(mText), AUnitName, AFiles, TTextLines.LineBreakOf(mText),
    mEdits) then
  begin
    AChanges.Add(AContext.TestUnit, mEdits);
  end;
end;

/// <summary>Zeilen der neuen Units in anderen Projektdateien und Listen; ein Hinweis bei den übrigen Dateien, die
/// die Ausgangsunit nennen. Die Hauptdatei und die Projektdatei des Projekts trägt RegisterUnit ein.</summary>
procedure AddCompanionEdits(AChanges: TWorkspaceChanges; const AContext: TSplitUnitContext; const AUnitName: string;
  const AFiles: TArray<TUnitSplitFile>);
var
  mFile, mText: string;
  mNewUnits: TArray<string>;
  mItem: TUnitSplitFile;
  mEdits: TArray<TTextEdit>;
  mCount: Integer;
begin
  mNewUnits := nil;
  for mItem in AFiles do
  begin
    if not mItem.Keeps then
    begin
      mNewUnits := mNewUnits + [mItem.UnitName];
    end;
  end;
  if not Assigned(AContext.ReadText) or (Length(mNewUnits) = 0) then
  begin
    Exit;
  end;
  for mFile in AContext.Companions do
  begin
    if (AContext.HasProject and (TPathKeys.Same(mFile, AContext.Project.FileName) or
      TPathKeys.Same(mFile, AContext.Project.MainSource))) or not AContext.ReadText(mFile, mText) then
    begin
      Continue;
    end;
    if TUnitSplitCompanions.Edits(mFile, mText, AUnitName, mNewUnits, mEdits) then
    begin
      AChanges.Add(mFile, mEdits);
      Continue;
    end;
    mCount := TUnitSplitCompanions.Mentions(mText, AUnitName);
    if (mCount > 0) and not TUnitSplitCompanions.IsEditable(mFile) then
    begin
      AChanges.Warn(cTexts[TSplitUnitProtocolText.CompanionMention].Fmt([ExtractFileName(mFile), AUnitName, mCount]));
    end;
  end;
end;

class function TSplitUnitProtocol.Execute(ATree: TSyntaxTree; const AFileName, AText: string; AMaxLines: Integer;
  const AGroups: TArray<TUnitSplitPlanGroup>; const AContext: TSplitUnitContext): TJSONObject;
var
  mProposal: TUnitSplitProposal;
  mFiles: TArray<TUnitSplitFile>;
  mFile: TUnitSplitFile;
  mReason, mNewFile, mDirectory: string;
  mChanges: TWorkspaceChanges;
  mNewUris: TArray<string>;
begin
  mProposal := Proposal(ATree, AFileName, AMaxLines, AGroups);
  if not TUnitSplitWriter.Write(AText, ATree, mProposal, IndexDeclares(AContext.Index), mFiles, mReason) then
  begin
    raise Failed(mReason);
  end;
  mDirectory := TProjectPaths.DirectoryOf(AFileName);
  CheckNewUnits(AContext, mDirectory, mFiles);
  mNewUris := nil;
  mChanges := TWorkspaceChanges.Create;
  try
    // documentChanges: erst die neuen Dateien, dann die Änderungen je Datei.
    for mFile in mFiles do
    begin
      if mFile.Keeps then
      begin
        mChanges.Add(AFileName, TTextChanges.Diff(AText, mFile.Text));
      end
      else
      begin
        mNewFile := TProjectPaths.Combine(mDirectory, mFile.UnitName + '.pas');
        mChanges.CreateFile(mNewFile, mFile.Text);
        mNewUris := mNewUris + [TDocumentUris.FromPath(mNewFile)];
      end;
    end;
    AddClientEdits(mChanges, AContext, AFileName, mProposal.UnitName, mFiles);
    AddTestUnitEdits(mChanges, AContext, mProposal.UnitName, mFiles);
    AddCompanionEdits(mChanges, AContext, mProposal.UnitName, mFiles);
    for mFile in mFiles do
    begin
      if not mFile.Keeps then
      begin
        mChanges.RegisterUnit(AContext.HasProject, AContext.Project, AContext.ReadText,
          TProjectPaths.Combine(mDirectory, mFile.UnitName + '.pas'), mFile.UnitName);
      end;
    end;
    WarnInheritedUses(mChanges, mNewUris);
    if Length(mProposal.MemberVisibility) > 0 then
    begin
      mChanges.Warn(cTexts[TSplitUnitProtocolText.MemberVisibility].Fmt([string.Join(', ',
        mProposal.MemberVisibility)]));
    end;
    Result := TJSONObject.Create;
    Result.AddPair('edit', mChanges.ToJson);
    Result.AddPair('files', TJsonBuild.Strings(mNewUris));
    Result.AddPair('warnings', mChanges.WarningsJson);
  finally
    mChanges.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.SplitUnit.Protocol', cTexts);

end.
