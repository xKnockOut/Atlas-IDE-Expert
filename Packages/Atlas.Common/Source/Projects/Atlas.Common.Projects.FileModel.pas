unit Atlas.Common.Projects.FileModel;

// Lesemodell der Projektdateien für die Prüfregeln der Projektdateien (#3125).
//
// .dpr/.dpk: Einträge der uses- bzw. contains-Klausel und die requires-Klausel aus dem Syntaxbaum
// (TSyntaxTreeCache, alle Zweige), dazu Formularkommentar, in-Pfad und ob ein Eintrag in einem
// $IF-Zweig steht. .dproj: Hauptdatei, gültige DCCReference-Einträge und die einzelnen Suchpfadeinträge je
// PropertyGroup. Bedingungen und Makros wertet TMSBuildProperties aus wie im TDprojReader; der Reader
// selbst bleibt unverändert.

interface

uses
  Atlas.Common.Projects.DprojReader;

type
  /// <summary>Eintrag der uses-Klausel einer .dpr bzw. der contains-Klausel einer .dpk.</summary>
  TProjectEntry = record
    UnitName: string;
    /// <summary>Pfad hinter "in" wie geschrieben; '' ohne.</summary>
    InPath: string;
    /// <summary>InPath relativ zum Ordner der Projektdatei aufgelöst; '' ohne InPath.</summary>
    FileName: string;
    /// <summary>Name aus dem Kommentar {frmHaupt} bzw. {frmHaupt: TFrame}; '' ohne.</summary>
    FormName: string;
    /// <summary>Zeile und Spalte des Unit-Namens, ab 1.</summary>
    Line, Column: Integer;
    /// <summary>Steht der Eintrag in einem $IF/$IFDEF-Zweig?</summary>
    InConditional: Boolean;
    /// <summary>Steht der Eintrag in einer weiteren uses- bzw. contains-Klausel hinter der ersten?</summary>
    SecondUses: Boolean;
  end;

  /// <summary>DCCReference einer .dproj, deren Bedingung gilt.</summary>
  TDprojReference = record
    /// <summary>Include nach Makroersetzung, relativ wie geschrieben.</summary>
    Include: string;
    /// <summary>Include relativ zum Ordner der .dproj aufgelöst.</summary>
    FileName: string;
    /// <summary>Inhalt des Unterelements &lt;Form&gt;; '' ohne.</summary>
    FormName: string;
    /// <summary>Zeile des Elements, ab 1; 0 wenn nicht gefunden.</summary>
    Line: Integer;
  end;

  /// <summary>Einzelner Eintrag einer Suchpfadliste in einer PropertyGroup, deren Bedingung gilt.</summary>
  TSearchPathEntry = record
    /// <summary>Eigenschaft, z. B. DCC_UnitSearchPath.</summary>
    ListName: string;
    /// <summary>Erste Konfiguration und Plattform, unter denen die Gruppe gilt.</summary>
    Config, Platform: string;
    /// <summary>Eintrag wie geschrieben und nach Makroersetzung relativ zur .dproj aufgelöst; Expanded ist ''
    /// bei Inherited und bei Resolved = False.</summary>
    Raw, Expanded: string;
    /// <summary>Zeile des Listenelements, ab 1; 0 wenn nicht gefunden.</summary>
    Line: Integer;
    /// <summary>False, wenn der Eintrag ein Makro nennt, das an dieser Stelle nicht gesetzt ist.</summary>
    Resolved: Boolean;
    /// <summary>Verweis auf den geerbten Wert, z. B. $(DCC_UnitSearchPath).</summary>
    &Inherited: Boolean;
  end;

  TProjectFileModel = record
    /// <summary>Einträge der uses-Klauseln einer .dpr bzw. der contains-Klausel einer .dpk.</summary>
    class function ReadSource(const AFileName, AText: string): TArray<TProjectEntry>; static;
    /// <summary>Namen der requires-Klausel einer .dpk.</summary>
    class function ReadRequires(const AText: string): TArray<string>; static;
    /// <summary>Hauptdatei und gültige DCCReference-Einträge; False bei ungültigem XML oder fehlendem
    /// &lt;Project&gt;.</summary>
    class function ReadDproj(const AFileName, AText: string; const AOptions: TDprojOptions;
      out AMainSource: string; out AReferences: TArray<TDprojReference>): Boolean; static;
    /// <summary>Einträge der Suchpfadlisten je gültiger PropertyGroup über alle Konfigurationen und
    /// Plattformen des Projekts, jeder Eintrag einmal; leer bei ungültigem XML.</summary>
    class function SearchPaths(const AFileName, AText: string;
      const AOptions: TDprojOptions): TArray<TSearchPathEntry>; static;
    /// <summary>Dieselbe Datei ohne Beachtung von Groß-/Kleinschreibung und Trenner / bzw. \?</summary>
    class function SameFile(const A, B: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.TextDocument,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.Internals.Xml,
  Atlas.Common.Projects.Internals.MSBuild;

const
  cSearchLists: array[0..3] of string = ('DCC_UnitSearchPath', 'DCC_IncludePath', 'DCC_ResourcePath',
    'DCC_ObjPath');

{ Quelltext }

function TreeOf(const AFileName, AText: string): ISharedSyntaxTree;
var
  mDocument: ITextDocument;
begin
  mDocument := TTextDocument.Create('file:///' + StringReplace(AFileName, '\', '/', [rfReplaceAll]),
    'objectpascal', 1, AText);
  Result := TSyntaxTreeCache.GetAll(mDocument);
end;

/// <summary>Schlüsselwort der Klausel ab AOffset (0-basiert): uses, contains oder requires.</summary>
function ClauseKeyword(const AText: string; AOffset: Integer): string;
var
  mStop: Integer;
begin
  mStop := AOffset + 1;
  while (mStop <= Length(AText)) and CharInSet(AText[mStop], ['A'..'Z', 'a'..'z']) do
  begin
    Inc(mStop);
  end;
  Result := LowerCase(Copy(AText, AOffset + 1, mStop - AOffset - 1));
end;

/// <summary>Neue Tiefe nach der Direktive {$…} ab AIndex (1-basiert, auf "{"): $IF… öffnet, $ENDIF/$IFEND
/// schließt.</summary>
function DirectiveDepth(const AText: string; AIndex, ADepth: Integer): Integer;
var
  mWord: string;
begin
  Result := ADepth;
  mWord := UpperCase(ClauseKeyword(AText, AIndex + 1));
  if (mWord = 'IF') or (mWord = 'IFDEF') or (mWord = 'IFNDEF') or (mWord = 'IFOPT') then
  begin
    Inc(Result);
  end
  else if ((mWord = 'ENDIF') or (mWord = 'IFEND')) and (Result > 0) then
  begin
    Dec(Result);
  end;
end;

/// <summary>Tiefe der $IF-Zweige vor AOffset (0-basiert); Zeichenketten, //-, {…}- und (*…*)-Kommentare
/// zählen nicht, nur {$…}-Direktiven.</summary>
function ConditionalDepth(const AText: string; AOffset: Integer): Integer;
var
  mIndex: Integer;
  mNext: Char;
begin
  Result := 0;
  mIndex := 1;
  while mIndex <= AOffset do
  begin
    mNext := #0;
    if mIndex < Length(AText) then
    begin
      mNext := AText[mIndex + 1];
    end;
    if AText[mIndex] = '''' then
    begin
      mIndex := PosEx('''', AText, mIndex + 1);
    end
    else if (AText[mIndex] = '/') and (mNext = '/') then
    begin
      mIndex := PosEx(#10, AText, mIndex);
    end
    else if (AText[mIndex] = '(') and (mNext = '*') then
    begin
      mIndex := PosEx('*)', AText, mIndex + 2);
      if mIndex > 0 then
      begin
        Inc(mIndex);
      end;
    end
    else if AText[mIndex] = '{' then
    begin
      if mNext = '$' then
      begin
        Result := DirectiveDepth(AText, mIndex, Result);
      end;
      mIndex := PosEx('}', AText, mIndex + 1);
    end;
    if mIndex = 0 then
    begin
      Exit;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Text zwischen den ersten beiden Hochkommas in ASlice; '' ohne.</summary>
function QuotedPath(const ASlice: string): string;
var
  mStart, mStop: Integer;
begin
  Result := '';
  mStart := Pos('''', ASlice);
  if mStart = 0 then
  begin
    Exit;
  end;
  mStop := PosEx('''', ASlice, mStart + 1);
  if mStop > 0 then
  begin
    Result := Copy(ASlice, mStart + 1, mStop - mStart - 1);
  end;
end;

/// <summary>Formularname aus dem Kommentar {Name} bzw. {Name: TTyp} direkt hinter AOffset (0-basiert).</summary>
function FormComment(const AText: string; AOffset: Integer): string;
var
  mIndex, mStop: Integer;
begin
  Result := '';
  mIndex := AOffset + 1;
  while (mIndex <= Length(AText)) and CharInSet(AText[mIndex], [' ', #9]) do
  begin
    Inc(mIndex);
  end;
  if (mIndex >= Length(AText)) or (AText[mIndex] <> '{') or (AText[mIndex + 1] = '$') then
  begin
    Exit;
  end;
  mStop := PosEx('}', AText, mIndex);
  if mStop = 0 then
  begin
    Exit;
  end;
  Result := Copy(AText, mIndex + 1, mStop - mIndex - 1);
  if Pos(':', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos(':', Result) - 1);
  end;
  Result := Trim(Result);
end;

function EntryOf(const AFileName, AText: string; AItem: TSyntaxNode; ASecond: Boolean): TProjectEntry;
begin
  Result := Default(TProjectEntry);
  Result.UnitName := AItem.Name;
  Result.InPath := QuotedPath(Copy(AText, AItem.StartOffset + 1, AItem.EndOffset - AItem.StartOffset));
  if Result.InPath <> '' then
  begin
    Result.FileName := TProjectPaths.Combine(TProjectPaths.DirectoryOf(AFileName), Result.InPath);
  end;
  Result.FormName := FormComment(AText, AItem.EndOffset);
  Result.Line := AItem.StartPos.Line + 1;
  Result.Column := AItem.StartPos.Character + 1;
  Result.InConditional := ConditionalDepth(AText, AItem.StartOffset) > 0;
  Result.SecondUses := ASecond;
end;

class function TProjectFileModel.ReadSource(const AFileName, AText: string): TArray<TProjectEntry>;
var
  mTree: ISharedSyntaxTree;
  mRoot, mClause: TSyntaxNode;
  mIndex, mItem: Integer;
  mClauses: Integer;
  mEntries: TList<TProjectEntry>;
begin
  Result := nil;
  mTree := TreeOf(AFileName, AText);
  if (mTree = nil) or (mTree.Tree = nil) or (mTree.Tree.Root = nil) then
  begin
    Exit;
  end;
  mRoot := mTree.Tree.Root;
  mClauses := 0;
  mEntries := TList<TProjectEntry>.Create;
  try
    for mIndex := 0 to mRoot.ChildCount - 1 do
    begin
      mClause := mRoot[mIndex];
      if (mClause.Kind <> TSyntaxKind.UsesClause) or
        (ClauseKeyword(AText, mClause.StartOffset) = 'requires') then
      begin
        Continue;
      end;
      for mItem := 0 to mClause.ChildCount - 1 do
      begin
        if (mClause[mItem].Kind = TSyntaxKind.UsedUnit) and (mClause[mItem].Name <> '') then
        begin
          mEntries.Add(EntryOf(AFileName, AText, mClause[mItem], mClauses > 0));
        end;
      end;
      Inc(mClauses);
    end;
    Result := mEntries.ToArray;
  finally
    mEntries.Free;
  end;
end;

class function TProjectFileModel.ReadRequires(const AText: string): TArray<string>;
var
  mTree: ISharedSyntaxTree;
  mRoot, mClause: TSyntaxNode;
  mIndex, mItem: Integer;
begin
  Result := nil;
  mTree := TreeOf('requires.dpk', AText);
  if (mTree = nil) or (mTree.Tree = nil) or (mTree.Tree.Root = nil) then
  begin
    Exit;
  end;
  mRoot := mTree.Tree.Root;
  for mIndex := 0 to mRoot.ChildCount - 1 do
  begin
    mClause := mRoot[mIndex];
    if (mClause.Kind = TSyntaxKind.UsesClause) and (ClauseKeyword(AText, mClause.StartOffset) = 'requires') then
    begin
      for mItem := 0 to mClause.ChildCount - 1 do
      begin
        if (mClause[mItem].Kind = TSyntaxKind.UsedUnit) and (mClause[mItem].Name <> '') then
        begin
          Result := Result + [mClause[mItem].Name];
        end;
      end;
    end;
  end;
end;

{ .dproj }

type
  /// <summary>Zeile ab 1 zu einer Stelle im Text; sucht Elemente der Reihe nach ab einem Zeiger.</summary>
  TTextCursor = record
    Text: string;
    Position: Integer;
    function LineAt(AIndex: Integer): Integer;
    /// <summary>Nächstes Vorkommen von ANeedle ab Position; setzt Position dahinter. 0 ohne Treffer.</summary>
    function Next(const ANeedle: string): Integer;
  end;

function TTextCursor.LineAt(AIndex: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  if AIndex <= 0 then
  begin
    Exit;
  end;
  Result := 1;
  for mIndex := 1 to AIndex - 1 do
  begin
    if Text[mIndex] = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

function TTextCursor.Next(const ANeedle: string): Integer;
begin
  Result := PosEx(ANeedle, Text, Position);
  if Result > 0 then
  begin
    Position := Result + Length(ANeedle);
  end;
end;

/// <summary>Wurzel &lt;Project&gt; oder nil bei ungültigem XML.</summary>
function ParseProject(const AText: string): TXmlElement;
begin
  try
    Result := TXmlReader.Parse(AText);
  except
    on EXmlError do
      Exit(nil);
  end;
  if Result.Name <> 'Project' then
  begin
    FreeAndNil(Result);
  end;
end;

procedure PresetProperties(AProperties: TMSBuildProperties; const AFileName, AConfig, APlatform: string;
  const AOptions: TDprojOptions);
var
  mVariable: TPair<string, string>;
begin
  for mVariable in AOptions.Variables do
  begin
    AProperties.SetValue(mVariable.Key, mVariable.Value);
  end;
  AProperties.SetValue('MSBuildProjectDirectory', TProjectPaths.DirectoryOf(AFileName));
  AProperties.SetValue('MSBuildProjectName', TProjectPaths.BaseName(AFileName));
  if AConfig <> '' then
  begin
    AProperties.SetValue('Config', AConfig);
  end;
  if APlatform <> '' then
  begin
    AProperties.SetValue('Platform', APlatform);
  end;
end;

/// <summary>Übernimmt die Eigenschaften einer gültigen PropertyGroup wie TDprojReader.</summary>
procedure ApplyGroup(AProperties: TMSBuildProperties; AGroup: TXmlElement; const AConfig, APlatform: string);
var
  mIndex: Integer;
  mItem: TXmlElement;
begin
  for mIndex := 0 to AGroup.ChildCount - 1 do
  begin
    mItem := AGroup[mIndex];
    if ((AConfig <> '') and SameText(mItem.Name, 'Config')) or
      ((APlatform <> '') and SameText(mItem.Name, 'Platform')) or
      not AProperties.Evaluate(mItem.Attribute('Condition')) then
    begin
      Continue;
    end;
    AProperties.SetValue(mItem.Name, AProperties.Expand(Trim(mItem.Text)));
  end;
end;

procedure ReadReferences(const ACursor: TTextCursor; AProperties: TMSBuildProperties; AGroup: TXmlElement;
  const ADirectory: string; AList: TList<TDprojReference>);
var
  mIndex: Integer;
  mItem, mForm: TXmlElement;
  mCursor: TTextCursor;
  mReference: TDprojReference;
  mRaw: string;
begin
  mCursor := ACursor;
  for mIndex := 0 to AGroup.ChildCount - 1 do
  begin
    mItem := AGroup[mIndex];
    if mItem.Name <> 'DCCReference' then
    begin
      Continue;
    end;
    mRaw := mItem.Attribute('Include');
    mReference := Default(TDprojReference);
    mReference.Line := mCursor.LineAt(mCursor.Next('Include="' + mRaw + '"'));
    if not AProperties.Evaluate(mItem.Attribute('Condition')) then
    begin
      Continue;
    end;
    mReference.Include := AProperties.Expand(mRaw);
    mReference.FileName := TProjectPaths.Combine(ADirectory, mReference.Include);
    mForm := mItem.Find('Form');
    if mForm <> nil then
    begin
      mReference.FormName := Trim(mForm.Text);
    end;
    AList.Add(mReference);
  end;
end;

class function TProjectFileModel.ReadDproj(const AFileName, AText: string; const AOptions: TDprojOptions;
  out AMainSource: string; out AReferences: TArray<TDprojReference>): Boolean;
var
  mRoot, mGroup: TXmlElement;
  mProperties: TMSBuildProperties;
  mList: TList<TDprojReference>;
  mCursor: TTextCursor;
  mIndex: Integer;
  mDirectory: string;
begin
  AMainSource := '';
  AReferences := nil;
  mRoot := ParseProject(AText);
  if mRoot = nil then
  begin
    Exit(False);
  end;
  mDirectory := TProjectPaths.DirectoryOf(AFileName);
  mProperties := TMSBuildProperties.Create(AOptions.FileExists);
  mList := TList<TDprojReference>.Create;
  try
    PresetProperties(mProperties, AFileName, AOptions.Config, AOptions.Platform, AOptions);
    mCursor.Text := AText;
    mCursor.Position := 1;
    for mIndex := 0 to mRoot.ChildCount - 1 do
    begin
      mGroup := mRoot[mIndex];
      if mGroup.Name = 'ItemGroup' then
      begin
        mCursor.Next('<ItemGroup');
        if mProperties.Evaluate(mGroup.Attribute('Condition')) then
        begin
          ReadReferences(mCursor, mProperties, mGroup, mDirectory, mList);
        end;
      end
      else if (mGroup.Name = 'PropertyGroup') and mProperties.Evaluate(mGroup.Attribute('Condition')) then
      begin
        ApplyGroup(mProperties, mGroup, AOptions.Config, AOptions.Platform);
      end;
    end;
    if mProperties.Get('MainSource') <> '' then
    begin
      AMainSource := TProjectPaths.Combine(mDirectory, mProperties.Get('MainSource'));
    end;
    AReferences := mList.ToArray;
    Result := True;
  finally
    mList.Free;
    mProperties.Free;
    mRoot.Free;
  end;
end;

/// <summary>Nennt ARaw nur Makros, die in AProperties gesetzt sind?</summary>
function MacrosKnown(AProperties: TMSBuildProperties; const ARaw: string): Boolean;
var
  mStart, mStop: Integer;
begin
  Result := True;
  mStart := Pos('$(', ARaw);
  while mStart > 0 do
  begin
    mStop := PosEx(')', ARaw, mStart);
    if (mStop = 0) or not AProperties.Has(Copy(ARaw, mStart + 2, mStop - mStart - 2)) then
    begin
      Exit(False);
    end;
    mStart := PosEx('$(', ARaw, mStop);
  end;
end;

/// <summary>Liest die Suchpfadlisten der Gruppe AGroupIndex; AKnown verhindert doppelte Einträge über mehrere Ziele
/// (Schlüssel aus Gruppe, Element und Eintrag, unabhängig von der gefundenen Zeile).</summary>
procedure ReadSearchGroup(const ACursor: TTextCursor; AProperties: TMSBuildProperties; AGroup: TXmlElement;
  AGroupIndex: Integer;
  const AFileName, AConfig, APlatform: string; AKnown: TDictionary<string, Boolean>;
  AList: TList<TSearchPathEntry>);
var
  mIndex, mPart: Integer;
  mItem: TXmlElement;
  mCursor: TTextCursor;
  mLine: Integer;
  mRaws: TArray<string>;
  mRaw, mKey: string;
  mEntry: TSearchPathEntry;
begin
  mCursor := ACursor;
  for mIndex := 0 to AGroup.ChildCount - 1 do
  begin
    mItem := AGroup[mIndex];
    if IndexText(mItem.Name, cSearchLists) < 0 then
    begin
      Continue;
    end;
    mLine := mCursor.LineAt(mCursor.Next('<' + mItem.Name));
    if not AProperties.Evaluate(mItem.Attribute('Condition')) then
    begin
      Continue;
    end;
    mRaws := TProjectPaths.SplitList(Trim(mItem.Text));
    for mPart := 0 to High(mRaws) do
    begin
      mRaw := mRaws[mPart];
      // Mit der Stelle in der Liste: derselbe Eintrag zweimal in einer Liste bleibt zweimal (#3127).
      mKey := IntToStr(AGroupIndex) + '|' + mItem.Name + '|' + IntToStr(mIndex) + '|' + IntToStr(mPart) + '|' +
        mRaw;
      if AKnown.ContainsKey(mKey) then
      begin
        Continue;
      end;
      AKnown.Add(mKey, True);
      mEntry := Default(TSearchPathEntry);
      mEntry.ListName := mItem.Name;
      mEntry.Config := AConfig;
      mEntry.Platform := APlatform;
      mEntry.Raw := mRaw;
      mEntry.Line := mLine;
      mEntry.&Inherited := SameText(mRaw, '$(' + mItem.Name + ')');
      mEntry.Resolved := mEntry.&Inherited or MacrosKnown(AProperties, mRaw);
      if mEntry.Resolved and not mEntry.&Inherited then
      begin
        mEntry.Expanded := TProjectPaths.Combine(TProjectPaths.DirectoryOf(AFileName), AProperties.Expand(mRaw));
      end;
      AList.Add(mEntry);
    end;
  end;
end;

procedure ReadSearchTarget(const AFileName, AText, AConfig, APlatform: string; const AOptions: TDprojOptions;
  ARoot: TXmlElement; AKnown: TDictionary<string, Boolean>; AList: TList<TSearchPathEntry>);
var
  mProperties: TMSBuildProperties;
  mCursor: TTextCursor;
  mIndex: Integer;
  mGroup: TXmlElement;
begin
  mProperties := TMSBuildProperties.Create(AOptions.FileExists);
  try
    PresetProperties(mProperties, AFileName, AConfig, APlatform, AOptions);
    mCursor.Text := AText;
    mCursor.Position := 1;
    for mIndex := 0 to ARoot.ChildCount - 1 do
    begin
      mGroup := ARoot[mIndex];
      if mGroup.Name <> 'PropertyGroup' then
      begin
        Continue;
      end;
      mCursor.Next('<PropertyGroup');
      if mProperties.Evaluate(mGroup.Attribute('Condition')) then
      begin
        ReadSearchGroup(mCursor, mProperties, mGroup, mIndex, AFileName, mProperties.Get('Config'),
          mProperties.Get('Platform'), AKnown, AList);
        ApplyGroup(mProperties, mGroup, AConfig, APlatform);
      end;
    end;
  finally
    mProperties.Free;
  end;
end;

/// <summary>AValue allein, wenn vorgegeben; sonst die Liste der Datei, ersatzweise '' (Vorgabe der Datei).</summary>
function TargetsOf(const AValue: string; const AFromFile: TArray<string>): TArray<string>;
begin
  if AValue <> '' then
  begin
    Result := TArray<string>.Create(AValue);
  end
  else if Length(AFromFile) > 0 then
  begin
    Result := AFromFile;
  end
  else
  begin
    Result := TArray<string>.Create('');
  end;
end;

class function TProjectFileModel.SearchPaths(const AFileName, AText: string;
  const AOptions: TDprojOptions): TArray<TSearchPathEntry>;
var
  mRoot: TXmlElement;
  mInfo: TProjectInfo;
  mKnown: TDictionary<string, Boolean>;
  mList: TList<TSearchPathEntry>;
  mConfig, mPlatform: string;
begin
  Result := nil;
  mRoot := ParseProject(AText);
  if mRoot = nil then
  begin
    Exit;
  end;
  mKnown := TDictionary<string, Boolean>.Create;
  mList := TList<TSearchPathEntry>.Create;
  try
    mInfo := TDprojReader.Read(AFileName, AText, AOptions);
    for mConfig in TargetsOf(AOptions.Config, mInfo.Configs) do
    begin
      for mPlatform in TargetsOf(AOptions.Platform, mInfo.Platforms) do
      begin
        ReadSearchTarget(AFileName, AText, mConfig, mPlatform, AOptions, mRoot, mKnown, mList);
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
    mKnown.Free;
    mRoot.Free;
  end;
end;

class function TProjectFileModel.SameFile(const A, B: string): Boolean;
begin
  Result := SameText(TProjectPaths.Normalize(StringReplace(A, '/', '\', [rfReplaceAll])),
    TProjectPaths.Normalize(StringReplace(B, '/', '\', [rfReplaceAll])));
end;

end.
