/// <summary>Ausgabe von find_references: Verwendungen nach Art gruppiert.</summary>
/// <remarks>
/// Ausgabe von find_references (#48, #2994): Verwendungen nach Art gruppiert (schreibend, Adresse, Aufrufe,
/// lesend, Typverweise, unbekannt), je Gruppe erst die sicheren, dann die erschlossenen Stellen (#1119).
/// Mit access nur die gewählten Arten, die übrigen als Zahl darunter; mit unit nur Units, deren Dateiname den
/// Text enthält; mit format "json" dieselben Stellen als JSON. Die Grenze von TMcpReferenceReport.cMaxPerGroup
/// gilt je Gruppe, damit bei einem viel gelesenen Feld die wenigen schreibenden Stellen nicht untergehen.</remarks>
unit Mcp.Internals.ReferenceReport;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Accesses,
  Atlas.Common.Semantics.ReferenceConfidence,
  Atlas.Common.Semantics.References;

type
  /// <summary>Argumente von find_references.</summary>
  TMcpReferenceRequest = record
    Name: string;
    /// <summary>Gezeigte Arten; alle bei access "all" oder ohne Angabe.</summary>
    Accesses: TIndexAccessSet;
    /// <summary>Nur Units, deren Dateiname diesen Text enthält (ohne Groß-/Kleinschreibung); '' = alle.</summary>
    UnitFilter: string;
    AsJson: Boolean;
    /// <summary>Nur der Name, alle Arten als Text.</summary>
    class function Named(const AName: string): TMcpReferenceRequest; static;
    /// <summary>Aus den Argumenten name, access (eine Art, mehrere mit Komma oder all), unit und format (text,
    /// json); EMcpToolError bei unbekannter Art oder unbekanntem Format.</summary>
    class function FromArguments(const AArguments: TJSONObject): TMcpReferenceRequest; static;
    /// <summary>Alle Arten gewählt?</summary>
    function AllAccesses: Boolean;
  end;

  /// <summary>Quelltext der Zeile ALine (ab 0) in AFileName, getrimmt; '' ohne.</summary>
  TMcpReferenceLineText = reference to function(const AFileName: string; ALine: Integer): string;

  TMcpReferenceReport = class
  public const
    /// <summary>Höchstzahl der Stellen je Art.</summary>
    cMaxPerGroup = 200;
  public
    /// <summary>Text oder JSON zu AFound, den Verwendungen von ALocation; AHint (z. B. mehrere Symbole dieses
    /// Namens) steht am Ende des Texts bzw. im Feld hint.</summary>
    class function Report(const AFound: TArray<TReferenceLocation>; const ALocation: TSymbolLocation;
      const ARequest: TMcpReferenceRequest; const ALineText: TMcpReferenceLineText; const AHint: string): string;
      static;
    /// <summary>" – erschlossen (interface): Aufruf über …" für erschlossene Treffer, sonst ''.</summary>
    class function ConfidenceSuffix(const AConfidence: TReferenceConfidence): string; static;
    /// <summary>Liegt AFileName in einer Unit, deren Dateiname AFilter enthält? Leerer Filter passt immer.
    /// </summary>
    class function UnitMatches(const AFileName, AFilter: string): Boolean; static;
    /// <summary>Projekt-Units (ohne Bibliotheken) von AIndex, deren Dateiname zu AFilter passt, nach Dateiname
    /// (find_value, find_output_source).</summary>
    class function ProjectFiles(const AIndex: ISymbolIndex; const AFilter: string): TArray<string>; static;
  end;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Localization.Texts,
  Mcp.Contract.Errors,
  Mcp.Internals.Server;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TReferenceReportText = (UsesOf, InferredCheckBeforeRenaming, More, Inferred, GroupWrite, GroupAddress, GroupCall,
    GroupRead, GroupType, GroupUnknown, Further, FurtherEntry, AccessInvalid, FormatInvalid, NoneInUnit);

const
  cTexts: array[TReferenceReportText] of TAtlasText = (
    (De: '%d Verwendungen von %s (%s:%d), %d sicher, %d erschlossen:';
     En: '%d uses of %s (%s:%d), %d certain, %d inferred:'),
    (De: '  Erschlossen, vor dem Umbenennen prüfen:'; En: '  Inferred, check before renaming:'),
    (De: '  … %d weitere'; En: '  … %d more'),
    (De: ' – erschlossen (%s): %s'; En: ' – inferred (%s): %s'),
    (De: 'Schreibend (%d):'; En: 'Writes (%d):'),
    (De: 'Adresse oder Übergabe an var/out (%d):'; En: 'Address or passed to var/out (%d):'),
    (De: 'Aufrufe (%d):'; En: 'Calls (%d):'),
    (De: 'Lesend (%d):'; En: 'Reads (%d):'),
    (De: 'Typverweise (%d):'; En: 'Type references (%d):'),
    (De: 'Art unbekannt (%d):'; En: 'Access unknown (%d):'),
    (De: 'Weitere: %s'; En: 'Further: %s'),
    (De: '%d mit access "%s"'; En: '%d with access "%s"'),
    (De: 'access: unbekannte Art "%s" (read, write, call, address, type, unknown oder all)';
     En: 'access: unknown kind "%s" (read, write, call, address, type, unknown or all)'),
    (De: 'format: "text" oder "json"'; En: 'format: "text" or "json"'),
    (De: 'Keine Verwendungen in Units mit "%s".'; En: 'No uses in units matching "%s".'));

  /// <summary>Reihenfolge der Gruppen: die Frage „wer setzt es?“ zuerst.</summary>
  cGroupOrder: array[0..5] of TIndexAccess = (TIndexAccess.Write, TIndexAccess.Address, TIndexAccess.Call,
    TIndexAccess.Read, TIndexAccess.TypeRef, TIndexAccess.Unknown);
  cGroupTexts: array[TIndexAccess] of TReferenceReportText = (TReferenceReportText.GroupUnknown,
    TReferenceReportText.GroupRead, TReferenceReportText.GroupWrite, TReferenceReportText.GroupCall,
    TReferenceReportText.GroupAddress, TReferenceReportText.GroupType);

{$SCOPEDENUMS OFF}

{ TMcpReferenceRequest }

class function TMcpReferenceRequest.Named(const AName: string): TMcpReferenceRequest;
begin
  Result := Default(TMcpReferenceRequest);
  Result.Name := AName;
  Result.Accesses := [Low(TIndexAccess)..High(TIndexAccess)];
end;

/// <summary>Arten aus AText (Komma-Liste, all); EMcpToolError bei unbekanntem Namen.</summary>
function ParseAccesses(const AText: string): TIndexAccessSet;
var
  mPart: string;
  mAccess: TIndexAccess;
begin
  if (Trim(AText) = '') or SameText(Trim(AText), 'all') then
  begin
    Exit([Low(TIndexAccess)..High(TIndexAccess)]);
  end;
  Result := [];
  for mPart in AText.Split([',']) do
  begin
    if not TIndexAccesses.TryParse(Trim(mPart), mAccess) then
    begin
      raise EMcpToolError.Create(cTexts[TReferenceReportText.AccessInvalid].Fmt([Trim(mPart)]));
    end;
    Include(Result, mAccess);
  end;
end;

class function TMcpReferenceRequest.FromArguments(const AArguments: TJSONObject): TMcpReferenceRequest;
var
  mFormat: string;
begin
  Result := Named(TMcpArgs.RequiredString(AArguments, 'name'));
  Result.Accesses := ParseAccesses(TMcpArgs.OptionalString(AArguments, 'access'));
  Result.UnitFilter := Trim(TMcpArgs.OptionalString(AArguments, 'unit'));
  mFormat := TMcpArgs.OptionalString(AArguments, 'format');
  if (mFormat <> '') and not SameText(mFormat, 'text') and not SameText(mFormat, 'json') then
  begin
    raise EMcpToolError.Create(cTexts[TReferenceReportText.FormatInvalid].Text);
  end;
  Result.AsJson := SameText(mFormat, 'json');
end;

function TMcpReferenceRequest.AllAccesses: Boolean;
begin
  Result := Accesses = [Low(TIndexAccess)..High(TIndexAccess)];
end;

{ TMcpReferenceReport }

class function TMcpReferenceReport.ConfidenceSuffix(const AConfidence: TReferenceConfidence): string;
begin
  if AConfidence.IsSure then
  begin
    Result := '';
  end
  else
  begin
    Result := cTexts[TReferenceReportText.Inferred].Fmt([AConfidence.ReasonName, AConfidence.Detail]);
  end;
end;

class function TMcpReferenceReport.UnitMatches(const AFileName, AFilter: string): Boolean;
begin
  Result := (AFilter = '') or ContainsText(ExtractFileName(AFileName.Replace('/', PathDelim)), AFilter);
end;

class function TMcpReferenceReport.ProjectFiles(const AIndex: ISymbolIndex; const AFilter: string): TArray<string>;
var
  mUnit: TUnitIndex;
  mFiles: TList<string>;
begin
  mFiles := TList<string>.Create;
  try
    for mUnit in AIndex.Units do
    begin
      if not mUnit.Library_ and TMcpReferenceReport.UnitMatches(mUnit.FileName, AFilter) then
      begin
        mFiles.Add(mUnit.FileName);
      end;
    end;
    mFiles.Sort(TComparer<string>.Construct(
      function(const A, B: string): Integer
      begin
        Result := CompareText(A, B);
        if Result = 0 then
        begin
          Result := CompareStr(A, B);
        end;
      end));
    Result := mFiles.ToArray;
  finally
    mFiles.Free;
  end;
end;

/// <summary>Stellen aus AFound in Units, die zu AFilter passen.</summary>
function InUnits(const AFound: TArray<TReferenceLocation>; const AFilter: string): TArray<TReferenceLocation>;
var
  mList: TList<TReferenceLocation>;
  mLocation: TReferenceLocation;
begin
  if AFilter = '' then
  begin
    Exit(AFound);
  end;
  mList := TList<TReferenceLocation>.Create;
  try
    for mLocation in AFound do
    begin
      if TMcpReferenceReport.UnitMatches(mLocation.FileName, AFilter) then
      begin
        mList.Add(mLocation);
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Stellen aus AFound der Art AAccess, die sicheren zuerst, sonst in der Reihenfolge der Suche.</summary>
function OfAccess(const AFound: TArray<TReferenceLocation>; AAccess: TIndexAccess): TArray<TReferenceLocation>;
var
  mList: TList<TReferenceLocation>;
  mLocation: TReferenceLocation;
  mPass: Integer;
begin
  mList := TList<TReferenceLocation>.Create;
  try
    // Erster Durchgang die sicheren, zweiter die erschlossenen.
    for mPass := 0 to 1 do
    begin
      for mLocation in AFound do
      begin
        if (mLocation.Access = AAccess) and (mLocation.Confidence.IsSure = (mPass = 0)) then
        begin
          mList.Add(mLocation);
        end;
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Zahl der sicheren Stellen in AFound.</summary>
function SureCount(const AFound: TArray<TReferenceLocation>): Integer;
var
  mLocation: TReferenceLocation;
begin
  Result := 0;
  for mLocation in AFound do
  begin
    if mLocation.Confidence.IsSure then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Zeilen der Gruppe AGroup (schon nach Sicherheit geordnet) bis zur Höchstzahl.</summary>
procedure AddGroup(ALines: TStrings; const AGroup: TArray<TReferenceLocation>; AAccess: TIndexAccess;
  const ALineText: TMcpReferenceLineText);
var
  mIndex: Integer;
  mLocation: TReferenceLocation;
begin
  ALines.Add(cTexts[cGroupTexts[AAccess]].Fmt([Length(AGroup)]));
  for mIndex := 0 to High(AGroup) do
  begin
    if mIndex >= TMcpReferenceReport.cMaxPerGroup then
    begin
      ALines.Add(cTexts[TReferenceReportText.More].Fmt([Length(AGroup) - mIndex]));
      Break;
    end;
    mLocation := AGroup[mIndex];
    // Erschlossene stehen hinter den sicheren: Nur die sicheren ändert ein Umbenennen ohne Prüfung.
    if not mLocation.Confidence.IsSure and ((mIndex = 0) or AGroup[mIndex - 1].Confidence.IsSure) then
    begin
      ALines.Add(cTexts[TReferenceReportText.InferredCheckBeforeRenaming].Text);
    end;
    ALines.Add(Format('  %s:%d: %s%s', [mLocation.FileName, mLocation.Range.StartPos.Line + 1,
      ALineText(mLocation.FileName, mLocation.Range.StartPos.Line),
      TMcpReferenceReport.ConfidenceSuffix(mLocation.Confidence)]));
  end;
end;

function TextReport(const AFound: TArray<TReferenceLocation>; const ALocation: TSymbolLocation;
  const ARequest: TMcpReferenceRequest; const ALineText: TMcpReferenceLineText; const AHint: string): string;
var
  mLines: TStringList;
  mAccess: TIndexAccess;
  mGroup: TArray<TReferenceLocation>;
  mFurther: string;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(cTexts[TReferenceReportText.UsesOf].Fmt([Length(AFound), ALocation.Symbol.QualifiedName,
      ALocation.FileName, ALocation.Symbol.SelectionRange.StartPos.Line + 1, SureCount(AFound),
      Length(AFound) - SureCount(AFound)]));
    if (Length(AFound) = 0) and (ARequest.UnitFilter <> '') then
    begin
      mLines.Add(cTexts[TReferenceReportText.NoneInUnit].Fmt([ARequest.UnitFilter]));
    end;
    mFurther := '';
    for mAccess in cGroupOrder do
    begin
      mGroup := OfAccess(AFound, mAccess);
      if Length(mGroup) = 0 then
      begin
        Continue;
      end;
      if mAccess in ARequest.Accesses then
      begin
        AddGroup(mLines, mGroup, mAccess, ALineText);
      end
      else
      begin
        mFurther := mFurther + IfThen(mFurther <> '', ', ') +
          cTexts[TReferenceReportText.FurtherEntry].Fmt([Length(mGroup), TIndexAccesses.Name(mAccess)]);
      end;
    end;
    if mFurther <> '' then
    begin
      mLines.Add(cTexts[TReferenceReportText.Further].Fmt([mFurther]));
    end;
    if AHint <> '' then
    begin
      mLines.Add(AHint);
    end;
    Result := TrimRight(mLines.Text);
  finally
    mLines.Free;
  end;
end;

function LocationJson(const ALocation: TReferenceLocation; const ALineText: TMcpReferenceLineText): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', ALocation.FileName);
  Result.AddPair('line', TJSONNumber.Create(ALocation.Range.StartPos.Line + 1));
  Result.AddPair('column', TJSONNumber.Create(ALocation.Range.StartPos.Character + 1));
  Result.AddPair('access', TIndexAccesses.Name(ALocation.Access));
  Result.AddPair('certain', TJSONBool.Create(ALocation.Confidence.IsSure));
  if not ALocation.Confidence.IsSure then
  begin
    Result.AddPair('reason', ALocation.Confidence.ReasonName);
  end;
  Result.AddPair('text', ALineText(ALocation.FileName, ALocation.Range.StartPos.Line));
end;

function JsonReport(const AFound: TArray<TReferenceLocation>; const ALocation: TSymbolLocation;
  const ARequest: TMcpReferenceRequest; const ALineText: TMcpReferenceLineText; const AHint: string): string;
var
  mRoot, mCounts: TJSONObject;
  mItems: TJSONArray;
  mAccess: TIndexAccess;
  mGroup: TArray<TReferenceLocation>;
  mIndex, mOmitted: Integer;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('symbol', ALocation.Symbol.QualifiedName);
    mRoot.AddPair('file', ALocation.FileName);
    mRoot.AddPair('line', TJSONNumber.Create(ALocation.Symbol.SelectionRange.StartPos.Line + 1));
    mRoot.AddPair('total', TJSONNumber.Create(Length(AFound)));
    mRoot.AddPair('certain', TJSONNumber.Create(SureCount(AFound)));
    mCounts := TJSONObject.Create;
    mRoot.AddPair('counts', mCounts);
    mItems := TJSONArray.Create;
    mRoot.AddPair('references', mItems);
    mOmitted := 0;
    for mAccess in cGroupOrder do
    begin
      mGroup := OfAccess(AFound, mAccess);
      mCounts.AddPair(TIndexAccesses.Name(mAccess), TJSONNumber.Create(Length(mGroup)));
      if not (mAccess in ARequest.Accesses) then
      begin
        Continue;
      end;
      for mIndex := 0 to High(mGroup) do
      begin
        if mIndex >= TMcpReferenceReport.cMaxPerGroup then
        begin
          Inc(mOmitted, Length(mGroup) - mIndex);
          Break;
        end;
        mItems.AddElement(LocationJson(mGroup[mIndex], ALineText));
      end;
    end;
    mRoot.AddPair('omitted', TJSONNumber.Create(mOmitted));
    if AHint <> '' then
    begin
      mRoot.AddPair('hint', AHint);
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

class function TMcpReferenceReport.Report(const AFound: TArray<TReferenceLocation>; const ALocation: TSymbolLocation;
  const ARequest: TMcpReferenceRequest; const ALineText: TMcpReferenceLineText; const AHint: string): string;
var
  mFound: TArray<TReferenceLocation>;
begin
  mFound := InUnits(AFound, ARequest.UnitFilter);
  if ARequest.AsJson then
  begin
    Result := JsonReport(mFound, ALocation, ARequest, ALineText, AHint);
  end
  else
  begin
    Result := TextReport(mFound, ALocation, ARequest, ALineText, AHint);
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.ReferenceReport', cTexts);

end.
