/// <summary>Sammelkorrektur aus dem Fenster „Atlas-Prüfung“ ohne VCL und Open Tools API: Dateien, Anfrage, Vorschau und
/// Auswahl.</summary>
/// <remarks>
/// Sammelkorrektur aus dem Fenster „Atlas-Prüfung“ (#1352), ohne VCL und Open
/// Tools API; der Dialog liest sie über IAtlasBulkFixPreview: „Alle sicheren Treffer von &lt;Regel&gt; korrigieren …“.
/// - Dateien: die der angezeigten Befunde dieser Regel (gefiltert, Bereich des
///   Fensters), jede einmal.
/// - Anfrage: Argumente für atlas.server.fixFindings ([{"rules": [Regel],
///   "files": [...]}]); der Server korrigiert wie --check --fix und schreibt
///   nichts.
/// - Vorschau: je Datei Korrekturen, Diff und WorkspaceEdit aus der Antwort;
///   verworfene Dateien (neue Syntaxfehler) stehen mit drin, lassen sich aber
///   nicht wählen. Gewählt sind anfangs alle übrigen; SelectedEdit fasst die
///   gewählten zu einem WorkspaceEdit zusammen (ein Rückgängig-Schritt je Datei
///   beim Anwenden, ein Satz im Änderungsprotokoll).</remarks>
unit Atlas.IDE.Rules.BulkFix.Internals.Preview;

interface

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Rules.BulkFix.Contract;

type
  TAtlasBulkFixPreview = class(TInterfacedObject, IAtlasBulkFixPreview)
  public const
    cCommand = 'atlas.server.fixFindings';
  private
    FRule: string;
    FSummary: string;
    FFiles: TArray<TAtlasBulkFixFile>;
    /// <summary>WorkspaceEdit je Datei, gleiche Reihenfolge wie FFiles.</summary>
    FEdits: TArray<TLspWorkspaceEdit>;
    /// <inheritdoc/>
    function GetRule: string;
    /// <inheritdoc/>
    function GetSummary: string;
    /// <inheritdoc/>
    function GetFile(AIndex: Integer): TAtlasBulkFixFile;
  public
    /// <summary>Aus der Antwort von atlas.server.fixFindings; nil oder Unlesbares ergibt eine leere Vorschau.
    /// </summary>
    constructor Create(const ARule: string; const AAnswer: TJSONValue);
    /// <summary>Dateien der Befunde von ARule in AFindings, jede einmal, in der Reihenfolge der Befunde.</summary>
    class function FilesOf(const AFindings: TArray<TAtlasFinding>; const ARule: string): TArray<string>; static;
    /// <summary>Argumente für atlas.server.fixFindings als JSON-Text.</summary>
    class function ArgumentsJson(const ARule: string; const AFiles: TArray<string>): string; overload; static;
    /// <summary>Wie ArgumentsJson für mehrere Regeln; mit AIgnoreBaseline korrigiert der Server auch die Treffer, die
    /// die Baseline ausblendet (Ansicht „Baseline“, #2606).</summary>
    class function ArgumentsJson(const ARules, AFiles: TArray<string>; AIgnoreBaseline: Boolean): string; overload;
      static;
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    procedure SetChecked(AIndex: Integer; AChecked: Boolean);
    /// <inheritdoc/>
    function SelectedCount: Integer;
    /// <inheritdoc/>
    function SelectedFixes: Integer;
    /// <summary>Alle Änderungen der gewählten Dateien in einem WorkspaceEdit.</summary>
    function SelectedEdit: TLspWorkspaceEdit;
    /// <summary>Name der Regel.</summary>
    property Rule: string read FRule;
    /// <summary>Zusammenfassung des Servers (Korrekturen je Regel, Übersprungenes).</summary>
    property Summary: string read FSummary;
    /// <summary>Dateien der Vorschau.</summary>
    property Files[AIndex: Integer]: TAtlasBulkFixFile read GetFile;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TAtlasBulkFixPreview }

constructor TAtlasBulkFixPreview.Create(const ARule: string; const AAnswer: TJSONValue);
var
  mItems: TJSONArray;
  mValue: TJSONValue;
  mItem: TJSONObject;
  mFile: TAtlasBulkFixFile;
  mEdit: TLspWorkspaceEdit;
  mCount: Integer;
begin
  inherited Create;
  FRule := ARule;
  FSummary := '';
  FFiles := nil;
  FEdits := nil;
  if not (AAnswer is TJSONObject) then
  begin
    Exit;
  end;
  FSummary := TJSONObject(AAnswer).GetValue<string>('summary', '');
  if not TJSONObject(AAnswer).TryGetValue<TJSONArray>('files', mItems) then
  begin
    Exit;
  end;
  // Höchstens eine Datei je Eintrag: Platz vorab, am Ende auf die gelesenen kürzen.
  SetLength(FEdits, mItems.Count);
  mCount := 0;
  for mValue in mItems do
  begin
    if not (mValue is TJSONObject) then
    begin
      Continue;
    end;
    mItem := TJSONObject(mValue);
    mFile := Default(TAtlasBulkFixFile);
    mFile.FileName := mItem.GetValue<string>('file', '');
    mFile.Fixes := mItem.GetValue<Integer>('fixes', 0);
    mFile.Rejected := mItem.GetValue<Boolean>('rejected', False);
    mFile.Cycle := mItem.GetValue<string>('cycle', '');
    mFile.Diff := mItem.GetValue<string>('diff', '');
    mEdit := TLspWorkspaceEditReader.FromJson(mItem.GetValue('edit'));
    // Ohne lesbares Edit lässt sich die Datei nicht anwenden: wie verworfen nicht wählbar.
    mFile.Editable := not mEdit.IsEmpty;
    mFile.Checked := not mFile.Rejected and mFile.Editable;
    if mFile.FileName <> '' then
    begin
      FFiles := FFiles + [mFile];
      FEdits[mCount] := mEdit;
      Inc(mCount);
    end;
  end;
  SetLength(FEdits, mCount);
end;

function TAtlasBulkFixPreview.GetRule: string;
begin
  Result := FRule;
end;

function TAtlasBulkFixPreview.GetSummary: string;
begin
  Result := FSummary;
end;

function TAtlasBulkFixPreview.GetFile(AIndex: Integer): TAtlasBulkFixFile;
begin
  Result := FFiles[AIndex];
end;

class function TAtlasBulkFixPreview.FilesOf(const AFindings: TArray<TAtlasFinding>;
  const ARule: string): TArray<string>;
var
  mFinding: TAtlasFinding;
  mName: string;
  mKnown: Boolean;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    if (mFinding.Category = TAtlasFindingCategory.Compiler) or not SameText(mFinding.Rule, ARule) or
      (mFinding.FileName = '') then
    begin
      Continue;
    end;
    mKnown := False;
    for mName in Result do
    begin
      if TPathKeys.Same(mName, mFinding.FileName) then
      begin
        mKnown := True;
      end;
    end;
    if not mKnown then
    begin
      Result := Result + [mFinding.FileName];
    end;
  end;
end;

class function TAtlasBulkFixPreview.ArgumentsJson(const ARule: string; const AFiles: TArray<string>): string;
begin
  Result := ArgumentsJson(TArray<string>.Create(ARule), AFiles, False);
end;

class function TAtlasBulkFixPreview.ArgumentsJson(const ARules, AFiles: TArray<string>;
  AIgnoreBaseline: Boolean): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
  mRules, mFiles: TJSONArray;
  mName: string;
begin
  mArguments := TJSONArray.Create;
  try
    mOptions := TJSONObject.Create;
    mArguments.AddElement(mOptions);
    mRules := TJSONArray.Create;
    for mName in ARules do
    begin
      mRules.Add(mName);
    end;
    mOptions.AddPair('rules', mRules);
    if AIgnoreBaseline then
    begin
      mOptions.AddPair('ignoreBaseline', TJSONBool.Create(True));
    end;
    mFiles := TJSONArray.Create;
    for mName in AFiles do
    begin
      mFiles.Add(mName);
    end;
    mOptions.AddPair('files', mFiles);
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

function TAtlasBulkFixPreview.Count: Integer;
begin
  Result := Length(FFiles);
end;

procedure TAtlasBulkFixPreview.SetChecked(AIndex: Integer; AChecked: Boolean);
begin
  if (AIndex < 0) or (AIndex > High(FFiles)) then
  begin
    Exit;
  end;
  FFiles[AIndex].Checked := AChecked and not FFiles[AIndex].Rejected and FFiles[AIndex].Editable;
end;

function TAtlasBulkFixPreview.SelectedCount: Integer;
var
  mFile: TAtlasBulkFixFile;
begin
  Result := 0;
  for mFile in FFiles do
  begin
    if mFile.Checked then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasBulkFixPreview.SelectedFixes: Integer;
var
  mFile: TAtlasBulkFixFile;
begin
  Result := 0;
  for mFile in FFiles do
  begin
    if mFile.Checked then
    begin
      Inc(Result, mFile.Fixes);
    end;
  end;
end;

function TAtlasBulkFixPreview.SelectedEdit: TLspWorkspaceEdit;
var
  mIndex: Integer;
begin
  Result := TLspWorkspaceEditReader.FromJson(nil);
  for mIndex := 0 to High(FFiles) do
  begin
    if FFiles[mIndex].Checked then
    begin
      Result.Files := Result.Files + FEdits[mIndex].Files;
    end;
  end;
end;

end.
