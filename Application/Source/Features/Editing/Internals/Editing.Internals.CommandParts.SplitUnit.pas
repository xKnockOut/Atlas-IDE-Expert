/// <summary>„Unit aufteilen“: Code-Aktion an zu langen Units und Befehle zum Durchrechnen und Anwenden.</summary>
/// <remarks>
/// „Unit aufteilen“ (#2154): Code-Aktion auf der Zeile unit zu langer Units, Befehle zum
/// Durchrechnen einer Zuordnung und zum Anwenden (Editing.Internals.SplitUnit.Protocol).</remarks>
unit Editing.Internals.CommandParts.SplitUnit;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Internals.CommandParts;

type
  TEditingSplitUnitCommands = class(TEditingCommandPart)
  private
    /// <summary>Die Datei liegt auf der Platte oder ist im Editor geöffnet.</summary>
    function Exists(const AFileName: string): Boolean;
    /// <summary>Datei der Testunit &lt;Name&gt;.Tests aus dem Index; '' ohne.</summary>
    function TestUnitOf(const AUnitName: string): string;
    /// <summary>Befehl Zuordnung durchrechnen.</summary>
    function Analyze(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Aufteilung anwenden.</summary>
    function Apply(const AArguments: TJSONArray): TJSONValue;
  public
    procedure Register(const ACommands: IServerCommandRegistrar); override;
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; override;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Text.Names,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Architecture.UnitSplit,
  Editing.Internals.SplitUnit.Protocol,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Contract;

type
{$SCOPEDENUMS ON}
  TSplitUnitPartText = (SplitUnit);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TSplitUnitPartText] of TAtlasText = (
    (De: 'Unit aufteilen'; En: 'Split unit'));

{ TEditingSplitUnitCommands }

procedure TEditingSplitUnitCommands.Register(const ACommands: IServerCommandRegistrar);
begin
  ACommands.Register(TSplitUnitProtocol.cAnalyzeCommand, Analyze);
  ACommands.Register(TSplitUnitProtocol.cApplyCommand, Apply);
end;

function TEditingSplitUnitCommands.Exists(const AFileName: string): Boolean;
begin
  Result := SourceExists(AFileName);
end;

function TEditingSplitUnitCommands.TestUnitOf(const AUnitName: string): string;
var
  mUnit: TUnitIndex;
begin
  Result := '';
  if (Index <> nil) and Index.FindUnit(AUnitName + '.Tests', mUnit) and not mUnit.Library_ then
  begin
    Result := mUnit.FileName;
  end;
end;

function TEditingSplitUnitCommands.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
var
  mSettings: TRefactoringSettings;
  mDocument: ITextDocument;
begin
  Result := nil;
  mSettings := Settings(AUri);
  if not TryOpen(AUri, mSettings.SplitUnit, mDocument) then
  begin
    Exit;
  end;
  Result := TSplitUnitProtocol.Actions(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, AUri, ARange.StartPos,
    mSettings.SplitUnitMaxLines);
end;

function TEditingSplitUnitCommands.Analyze(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mDocument: ITextDocument;
  mOptions: TJSONValue;
  mGroups: TArray<TUnitSplitPlanGroup>;
begin
  // Argumente: URI, optional {"groups"}.
  Require(AArguments, ['uri']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).SplitUnit, Disabled(cTexts[TSplitUnitPartText.SplitUnit].Text,
    'refactoring.splitUnit'));
  mOptions := nil;
  if AArguments.Count > 1 then
  begin
    mOptions := AArguments.Items[1];
  end;
  mGroups := TSplitUnitProtocol.ReadGroups(mOptions);
  Result := TSplitUnitProtocol.Analyze(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, TDocumentUris.ToPath(mUri),
    Settings(mUri).SplitUnitMaxLines, mGroups);
  Log(Format('Unit aufteilen: %d Gruppen vorgegeben', [Length(mGroups)]));
end;

function TEditingSplitUnitCommands.Apply(const AArguments: TJSONArray): TJSONValue;
var
  mUri, mFileName: string;
  mDocument: ITextDocument;
  mContext: TSplitUnitContext;
  mOptions: TJSONValue;
  mAnswer: TJSONObject;
begin
  // Argumente: URI, {"groups"}.
  Require(AArguments, ['uri', 'groups']);
  mUri := AArguments.Items[0].Value;
  mDocument := Open(mUri, Settings(mUri).SplitUnit, Disabled(cTexts[TSplitUnitPartText.SplitUnit].Text,
    'refactoring.splitUnit'));
  mFileName := TDocumentUris.ToPath(mUri);
  mOptions := AArguments.Items[1];
  mContext := Default(TSplitUnitContext);
  mContext.Index := Index;
  mContext.Files := ProjectFiles;
  mContext.Companions := CompanionFiles(mFileName);
  mContext.TestUnit := TestUnitOf(TTextNames.UnitNameOf(mFileName));
  mContext.ReadText := Reader;
  mContext.Exists := Exists;
  mContext.HasProject := Project(mFileName, mContext.Project);
  mAnswer := TSplitUnitProtocol.Execute(TSyntaxTreeCache.Get(mDocument, SourceOf, nil).Tree, mFileName, mDocument.Text,
    Settings(mUri).SplitUnitMaxLines, TSplitUnitProtocol.ReadGroups(mOptions), mContext);
  Log(Format('Unit aufteilen: %d neue Units', [Count(mAnswer, 'files')]));
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.CommandParts.SplitUnit', cTexts);

end.
