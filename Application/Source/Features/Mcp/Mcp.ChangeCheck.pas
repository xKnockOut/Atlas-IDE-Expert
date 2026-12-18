/// <summary>check_changes: prüft die geplanten Texte mehrerer Dateien zusammen, ohne zu schreiben.</summary>
/// <remarks>
/// check_changes (#3923): prüft die geplanten Texte mehrerer Dateien zusammen, ohne zu schreiben. Die geplanten
/// Units liegen als Überlagerung in einer Kopie des Index (der Index selbst bleibt unverändert), und check_code
/// prüft jede geplante Datei gegen diese Kopie: Namen aus den anderen geplanten Dateien sind dort bekannt.
/// Danach vergleicht es die Deklarationen im interface vorher und nachher und sucht in den nicht geänderten Units,
/// die eine geänderte Unit einbinden, Stellen, die nicht mehr passen: entfernte oder umbenannte Deklarationen
/// (nicht mehr auflösbar), Aufrufe, deren Argumentzahl nur zur alten Signatur passt, Overrides mit der alten
/// Parameterzahl, und Verwendungen von Routinen, Feldern und Eigenschaften mit geänderten Typen (zum Prüfen
/// genannt). Die Regelbefunde sehen den gespeicherten Index, nur die Namensprüfung die Überlagerung.</remarks>
unit Mcp.ChangeCheck;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.References,
  Mcp.Contract,
  Mcp.CodeTools;

type
  /// <summary>Geplanter Text einer Datei: die ganze Unit oder mit StartLine &gt; 0 der Ersatz für die Zeilen
  /// StartLine..EndLine (wie check_code).</summary>
  TMcpPlannedFile = record
    FileName: string;
    Text: string;
    StartLine: Integer;
    EndLine: Integer;
  end;

  TMcpChangeCheckRequest = record
    Files: TArray<TMcpPlannedFile>;
    /// <summary>Nicht geänderte Verwender geänderter Deklarationen prüfen.</summary>
    Dependents: Boolean;
    /// <summary>Zeitlimit der Verwender-Prüfung in ms; 0 = ohne.</summary>
    TimeoutMs: Integer;
    /// <summary>Abbruch des Clients; nil = nie.</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Argumente von check_changes; AResolve prüft und löst jeden Pfad auf. EMcpToolError ohne Dateien,
    /// mit mehr als 20, mit einer Datei doppelt oder mit einem Eintrag ohne file oder text.</summary>
    class function Parse(const AArguments: TJSONObject; const AResolve: TFunc<string, string>):
      TMcpChangeCheckRequest; static;
  end;

  TMcpChangeCheck = class
  private
    FCode: TMcpCodeTools;
    FIndex: ISymbolIndex;
    FReadText: TReferenceReadText;
  public
    /// <summary>ACode prüft wie check_code, AIndex ist der gespeicherte Stand, AReadText liest gespeicherte
    /// Dateien. ACode gehört dem Aufrufer.</summary>
    constructor Create(ACode: TMcpCodeTools; const AIndex: ISymbolIndex; const AReadText: TReferenceReadText);
    /// <summary>Bericht von check_changes: Befunde je geplanter Datei, geänderte Deklarationen und Verwender, die
    /// nicht mehr passen.</summary>
    function Run(const AScope: TMcpRuleScope; const ARequest: TMcpChangeCheckRequest): string;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.StrUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Semantics.UnresolvedNames,
  Mcp.Server,
  Atlas.Text.Names,
  Atlas.Text.Lines,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts;

type
{$SCOPEDENUMS ON}
  TChangeCheckText = (TooManyFiles, FileTwice, EntryInvalid, Header, NoDeclarationChanges, DeclarationChanges,
    Removed, Changed, DependentsOff, DependentsClean, DependentsFound, RemovedUse, ArityUse, OverrideUse, TypesUse,
    MoreSites, MoreDependents, TimeLimit, Cancelled, SameNames);

  /// <summary>Art einer geänderten Deklaration: entfernt, andere Parameterzahl, andere Typen.</summary>
  TChangeKind = (Removed, Arity, Types);
{$SCOPEDENUMS OFF}

  TDeclarationChange = record
    Kind: TChangeKind;
    UnitName: string;
    Before: TIndexSymbol;
    /// <summary>Neue Deklaration; leer bei Removed.</summary>
    After: TIndexSymbol;
  end;

  /// <summary>Geplante Unit: neuer Text, Stand im Index vorher (HasBefore) und nachher.</summary>
  TPlannedUnit = record
    FileName: string;
    Text: string;
    HasBefore: Boolean;
    Before: TUnitIndex;
    After: TUnitIndex;
  end;

  /// <summary>Nicht geänderte Unit, die eine geänderte einbindet, mit den Änderungen, die sie sehen kann.</summary>
  TDependent = record
    FileName: string;
    Changes: TArray<TDeclarationChange>;
  end;

  /// <summary>Stelle eines Verwenders: Zeile ab 1 und Meldung.</summary>
  TSite = record
    FileName: string;
    Line: Integer;
    Message: string;
    /// <summary>Quelltext der Zeile ohne Einrückung.</summary>
    Code: string;
  end;

const
  cMaxFiles = 20;
  cMaxDependents = 200;
  cMaxSites = 100;

  cTexts: array[TChangeCheckText] of TAtlasText = (
    (De: 'Höchstens %d Dateien, angegeben sind %d'; En: 'At most %d files, %d are given'),
    (De: 'Datei %s steht mehrfach in files'; En: 'File %s is listed more than once in files'),
    (De: 'Jeder Eintrag in files braucht file und text'; En: 'Every entry in files needs file and text'),
    (De: '%d geplante Dateien zusammen geprüft (Namen gegen die Überlagerung, Regelbefunde mit dem gespeicherten ' +
      'Index):';
     En: '%d planned files checked together (names against the overlay, rule findings with the saved index):'),
    (De: 'Keine geänderten Deklarationen im interface.'; En: 'No changed declarations in the interface.'),
    (De: 'Geänderte Deklarationen im interface: %d'; En: 'Changed declarations in the interface: %d'),
    (De: '  %s: %s entfernt'; En: '  %s: %s removed'),
    (De: '  %s: %s → %s'; En: '  %s: %s → %s'),
    (De: 'Verwender nicht geprüft (dependents = false).'; En: 'Dependents not checked (dependents = false).'),
    (De: 'Verwender: %d Units geprüft, keine Stelle passt nicht mehr.';
     En: 'Dependents: %d units checked, no place stopped fitting.'),
    (De: 'Verwender: %d Units geprüft, %d Stellen passen nicht mehr oder sind zu prüfen:';
     En: 'Dependents: %d units checked, %d places no longer fit or need a check:'),
    (De: '"%s" gibt es nicht mehr (%s)'; En: '"%s" no longer exists (%s)'),
    (De: '%d Argumente, erwartet jetzt %s'; En: '%d arguments, now expects %s'),
    (De: 'override %s passt nicht mehr zu %s'; En: 'override %s no longer matches %s'),
    (De: 'prüfen: jetzt %s, vorher %s'; En: 'check: now %s, before %s'),
    (De: '  … %d weitere Stellen'; En: '  … %d more places'),
    (De: 'Höchstzahl von %d Verwendern erreicht: %d nicht geprüft.';
     En: 'Maximum of %d dependents reached: %d not checked.'),
    (De: 'Zeitlimit von %d ms erreicht: %d Verwender nicht geprüft.';
     En: 'Time limit of %d ms reached: %d dependents not checked.'),
    (De: 'Abgebrochen: %d Verwender nicht geprüft.'; En: 'Cancelled: %d dependents not checked.'),
    (De: 'Hinweis: Verwender werden über den Namen gefunden; gleichnamige Mitglieder anderer Typen können ' +
      'mitgezählt sein.';
     En: 'Note: dependents are found by name; members of the same name in other types may be included.'));

{ TMcpChangeCheckRequest }

function PlannedOf(AValue: TJSONValue; const AResolve: TFunc<string, string>): TMcpPlannedFile;
var
  mEntry: TJSONObject;
  mFileName: string;
begin
  Result := Default(TMcpPlannedFile);
  if not (AValue is TJSONObject) then
  begin
    raise EMcpToolError.Create(cTexts[TChangeCheckText.EntryInvalid].Text);
  end;
  mEntry := TJSONObject(AValue);
  if not mEntry.TryGetValue<string>('file', mFileName) or not mEntry.TryGetValue<string>('text', Result.Text) then
  begin
    raise EMcpToolError.Create(cTexts[TChangeCheckText.EntryInvalid].Text);
  end;
  Result.FileName := AResolve(mFileName);
  if not mEntry.TryGetValue<Integer>('startLine', Result.StartLine) then
  begin
    Result.StartLine := 0;
  end;
  if not mEntry.TryGetValue<Integer>('endLine', Result.EndLine) then
  begin
    Result.EndLine := Result.StartLine;
  end;
end;

procedure CheckDistinct(const AFiles: TArray<TMcpPlannedFile>);
var
  mIndex, mOther: Integer;
begin
  for mIndex := 1 to High(AFiles) do
  begin
    for mOther := 0 to mIndex - 1 do
    begin
      if SameText(AFiles[mIndex].FileName, AFiles[mOther].FileName) then
      begin
        raise EMcpToolError.Create(cTexts[TChangeCheckText.FileTwice].Fmt([AFiles[mIndex].FileName]));
      end;
    end;
  end;
end;

class function TMcpChangeCheckRequest.Parse(const AArguments: TJSONObject;
  const AResolve: TFunc<string, string>): TMcpChangeCheckRequest;
var
  mFiles: TJSONArray;
  mIndex: Integer;
begin
  Result := Default(TMcpChangeCheckRequest);
  if (AArguments = nil) or not AArguments.TryGetValue<TJSONArray>('files', mFiles) or (mFiles.Count = 0) then
  begin
    raise EMcpToolError.Create(TRequestTexts.Missing(['files']));
  end;
  if mFiles.Count > cMaxFiles then
  begin
    raise EMcpToolError.Create(cTexts[TChangeCheckText.TooManyFiles].Fmt([cMaxFiles, mFiles.Count]));
  end;
  SetLength(Result.Files, mFiles.Count);
  for mIndex := 0 to mFiles.Count - 1 do
  begin
    Result.Files[mIndex] := PlannedOf(mFiles.Items[mIndex], AResolve);
  end;
  CheckDistinct(Result.Files);
  if not AArguments.TryGetValue<Boolean>('dependents', Result.Dependents) then
  begin
    Result.Dependents := True;
  end;
end;

{ Deklarationen vorher und nachher }

function IsRoutine(AKind: TIndexSymbolKind): Boolean;
begin
  Result := AKind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
end;

/// <summary>Von anderen Units aus sichtbar: im interface, nicht privat, unter der aktiven Konfiguration.</summary>
function Visible(const ASymbol: TIndexSymbol): Boolean;
begin
  Result := ASymbol.InInterface and not ASymbol.Unavailable and
    not (ASymbol.Visibility in [TIndexVisibility.Private, TIndexVisibility.StrictPrivate]);
end;

/// <summary>Sichtbare Symbole in AUnit mit dem qualifizierten Namen AQualified (Überladungen).</summary>
function Named(const AUnit: TUnitIndex; const AQualified: string): TArray<TIndexSymbol>;
var
  mSymbol: TIndexSymbol;
begin
  Result := nil;
  for mSymbol in AUnit.Symbols do
  begin
    if Visible(mSymbol) and SameText(mSymbol.QualifiedName, AQualified) then
    begin
      Result := Result + [mSymbol];
    end;
  end;
end;

function SameTypes(const ABefore, AAfter: TIndexSymbol): Boolean;
var
  mIndex: Integer;
begin
  Result := SameText(ABefore.TypeName, AAfter.TypeName) and (Length(ABefore.ParamTypes) = Length(AAfter.ParamTypes));
  for mIndex := 0 to High(ABefore.ParamTypes) do
  begin
    Result := Result and SameText(ABefore.ParamTypes[mIndex], AAfter.ParamTypes[mIndex]);
  end;
end;

/// <summary>Art der Änderung von ABefore (eine Deklaration) zu AAfter; False ohne Änderung oder bei
/// Überladungen, die sich nicht eindeutig zuordnen lassen.</summary>
function KindOf(const ABefore: TArray<TIndexSymbol>; const AAfter: TArray<TIndexSymbol>;
  out AKind: TChangeKind): Boolean;
begin
  AKind := TChangeKind.Removed;
  if Length(AAfter) = 0 then
  begin
    Exit(True);
  end;
  if (Length(ABefore) <> 1) or (Length(AAfter) <> 1) then
  begin
    Exit(False);
  end;
  AKind := TChangeKind.Types;
  if IsRoutine(ABefore[0].Kind) and ((ABefore[0].MinArgs <> AAfter[0].MinArgs) or
    (ABefore[0].MaxArgs <> AAfter[0].MaxArgs)) then
  begin
    AKind := TChangeKind.Arity;
    Exit(True);
  end;
  Result := (IsRoutine(ABefore[0].Kind) or (ABefore[0].Kind in [TIndexSymbolKind.Field, TIndexSymbolKind.Property_,
    TIndexSymbolKind.Variable, TIndexSymbolKind.Constant])) and not SameTypes(ABefore[0], AAfter[0]);
end;

/// <summary>Mitglied eines Typs, den AAfter nicht mehr hat: Das meldet schon der Typ.</summary>
function InRemovedType(const ASymbol: TIndexSymbol; const AAfter: TUnitIndex): Boolean;
begin
  Result := (ASymbol.Container <> '') and (Length(Named(AAfter, ASymbol.Container)) = 0);
end;

/// <summary>Geänderte Deklarationen im interface von ABefore zu AAfter.</summary>
function ChangesOf(const ABefore, AAfter: TUnitIndex): TArray<TDeclarationChange>;
var
  mSeen: TStringList;
  mSymbol: TIndexSymbol;
  mOld, mNew: TArray<TIndexSymbol>;
  mChange: TDeclarationChange;
begin
  Result := nil;
  mSeen := TStringList.Create;
  try
    mSeen.Sorted := True;
    mSeen.CaseSensitive := False;
    for mSymbol in ABefore.Symbols do
    begin
      if not Visible(mSymbol) or (mSeen.IndexOf(mSymbol.QualifiedName) >= 0) then
      begin
        Continue;
      end;
      mSeen.Add(mSymbol.QualifiedName);
      mOld := Named(ABefore, mSymbol.QualifiedName);
      mNew := Named(AAfter, mSymbol.QualifiedName);
      if KindOf(mOld, mNew, mChange.Kind) and not ((mChange.Kind = TChangeKind.Removed) and
        InRemovedType(mSymbol, AAfter)) then
      begin
        mChange.UnitName := ABefore.UnitName;
        mChange.Before := mOld[0];
        mChange.After := Default(TIndexSymbol);
        if Length(mNew) > 0 then
        begin
          mChange.After := mNew[0];
        end;
        Result := Result + [mChange];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

{ Stellen in einem Verwender }

/// <summary>Tokens ohne Kommentare und Direktiven.</summary>
function CodeTokens(const AText: string): TArray<TPascalToken>;
begin
  Result := TPascalLexer.CodeTokens(AText);
end;

/// <summary>Steht der Name an AIndex im Kopf einer Routine oder Eigenschaft (procedure TFoo.Bar)?</summary>
function InDeclaration(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mBefore: Integer;
begin
  mBefore := AIndex - 1;
  if (mBefore >= 1) and ATokens[mBefore].IsSymbol('.') then
  begin
    mBefore := mBefore - 2;
  end;
  Result := (mBefore >= 0) and (ATokens[mBefore].IsKeyword('procedure') or ATokens[mBefore].IsKeyword('function') or
    ATokens[mBefore].IsKeyword('constructor') or ATokens[mBefore].IsKeyword('destructor') or
    ATokens[mBefore].IsKeyword('property'));
end;

/// <summary>Zahl der Argumente hinter dem Namen an AIndex: 0 ohne Klammer, sonst die Kommas auf oberster Ebene
/// plus eins.</summary>
function ArgumentsAfter(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mDepth, mPos: Integer;
begin
  mPos := AIndex + 1;
  if (mPos > High(ATokens)) or not ATokens[mPos].IsSymbol('(') then
  begin
    Exit(0);
  end;
  if (mPos < High(ATokens)) and ATokens[mPos + 1].IsSymbol(')') then
  begin
    Exit(0);
  end;
  Result := 1;
  mDepth := 0;
  while mPos <= High(ATokens) do
  begin
    if ATokens[mPos].IsSymbol('(') or ATokens[mPos].IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if ATokens[mPos].IsSymbol(')') or ATokens[mPos].IsSymbol(']') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Break;
      end;
    end
    else if (mDepth = 1) and ATokens[mPos].IsSymbol(',') then
    begin
      Inc(Result);
    end;
    Inc(mPos);
  end;
end;

function Fits(const ASymbol: TIndexSymbol; ACount: Integer): Boolean;
begin
  Result := (ACount >= ASymbol.MinArgs) and (ACount <= ASymbol.MaxArgs);
end;

function SiteOf(const AFileName: string; ALine: Integer; const AMessage: string): TSite;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Message := AMessage;
  Result.Code := '';
end;

/// <summary>Meldung zur Stelle ATokens[AIndex] für AChange; '' wenn sie passt.</summary>
function UseMessage(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AChange: TDeclarationChange):
  string;
var
  mCount: Integer;
begin
  Result := '';
  if InDeclaration(ATokens, AIndex) then
  begin
    Exit;
  end;
  case AChange.Kind of
    TChangeKind.Arity:
      begin
        mCount := ArgumentsAfter(ATokens, AIndex);
        if Fits(AChange.Before, mCount) and not Fits(AChange.After, mCount) then
        begin
          Result := cTexts[TChangeCheckText.ArityUse].Fmt([mCount, AChange.After.Signature]);
        end;
      end;
    TChangeKind.Types:
      Result := cTexts[TChangeCheckText.TypesUse].Fmt([AChange.After.Signature, AChange.Before.Signature]);
    TChangeKind.Removed:
      ; // Entfernte Deklarationen meldet die Verwender-Prüfung gesondert.
  end;
end;

/// <summary>Aufrufe und Verwendungen in ATokens, die zu einer geänderten Signatur oder einem geänderten Typ nicht
/// mehr passen; je Zeile und Änderung eine Stelle.</summary>
function UseSites(const AFileName: string; const ATokens: TArray<TPascalToken>;
  const AChanges: TArray<TDeclarationChange>): TArray<TSite>;
var
  mIndex, mLastLine: Integer;
  mChange: TDeclarationChange;
  mMessage: string;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    mLastLine := -1;
    for mIndex := 0 to High(ATokens) do
    begin
      if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and (ATokens[mIndex].StartPos.Line <> mLastLine) and
        SameText(ATokens[mIndex].Text, mChange.Before.Name) then
      begin
        mMessage := UseMessage(ATokens, mIndex, mChange);
        if mMessage <> '' then
        begin
          mLastLine := ATokens[mIndex].StartPos.Line;
          Result := Result + [SiteOf(AFileName, mLastLine + 1, mMessage)];
        end;
      end;
    end;
  end;
end;

/// <summary>Overrides in AUnit, deren Parameterzahl nur zur alten Signatur einer geänderten Methode passt.
/// </summary>
function OverrideSites(const AUnit: TUnitIndex; const AChanges: TArray<TDeclarationChange>): TArray<TSite>;
var
  mSymbol: TIndexSymbol;
  mChange: TDeclarationChange;
begin
  Result := nil;
  for mSymbol in AUnit.Symbols do
  begin
    if not mSymbol.HasDirective('override') then
    begin
      Continue;
    end;
    for mChange in AChanges do
    begin
      if (mChange.Kind = TChangeKind.Arity) and SameText(mSymbol.Name, mChange.Before.Name) and
        (mSymbol.MinArgs = mChange.Before.MinArgs) and (mSymbol.MaxArgs = mChange.Before.MaxArgs) then
      begin
        Result := Result + [SiteOf(AUnit.FileName, mSymbol.SelectionRange.StartPos.Line + 1,
          cTexts[TChangeCheckText.OverrideUse].Fmt([mSymbol.QualifiedName, mChange.After.Signature]))];
      end;
    end;
  end;
end;

/// <summary>Die entfernte Deklaration zum nicht auflösbaren Namen AName; False, wenn keine passt.</summary>
function RemovedNamed(const AChanges: TArray<TDeclarationChange>; const AName: string;
  out AChange: TDeclarationChange): Boolean;
var
  mChange: TDeclarationChange;
begin
  for mChange in AChanges do
  begin
    if (mChange.Kind = TChangeKind.Removed) and (SameText(AName, mChange.Before.Name) or
      EndsText('.' + mChange.Before.Name, AName)) then
    begin
      AChange := mChange;
      Exit(True);
    end;
  end;
  AChange := Default(TDeclarationChange);
  Result := False;
end;

{ TMcpChangeCheck }

constructor TMcpChangeCheck.Create(ACode: TMcpCodeTools; const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText);
begin
  inherited Create;
  FCode := ACode;
  FIndex := AIndex;
  FReadText := AReadText;
end;

/// <summary>Geplante Units: neuer Text samt Stand vorher (Index, sonst gespeicherte Datei) und nachher.</summary>
function PlannedUnits(ACode: TMcpCodeTools; const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
  const AFiles: TArray<TMcpPlannedFile>): TArray<TPlannedUnit>;
var
  mIndex: Integer;
  mSaved: string;
  mDefines: TArray<string>;
begin
  SetLength(Result, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    Result[mIndex].FileName := AFiles[mIndex].FileName;
    Result[mIndex].Text := ACode.CheckedText(AFiles[mIndex].FileName, AFiles[mIndex].Text, AFiles[mIndex].StartLine,
      AFiles[mIndex].EndLine);
    mDefines := TPascalSources.ForFile(ACode.CheckSource, AFiles[mIndex].FileName).Defines;
    Result[mIndex].After := TIndexExtractor.ExtractText(Result[mIndex].Text, AFiles[mIndex].FileName, mDefines);
    Result[mIndex].HasBefore := AIndex.FindFile(AFiles[mIndex].FileName, Result[mIndex].Before);
    if not Result[mIndex].HasBefore and Assigned(AReadText) and AReadText(AFiles[mIndex].FileName, mSaved) then
    begin
      Result[mIndex].Before := TIndexExtractor.ExtractText(mSaved, AFiles[mIndex].FileName, mDefines);
      Result[mIndex].HasBefore := True;
    end;
  end;
end;

function IsPlanned(const APlanned: TArray<TPlannedUnit>; const AFileName: string): Boolean;
var
  mPlanned: TPlannedUnit;
begin
  for mPlanned in APlanned do
  begin
    if SameText(mPlanned.FileName, AFileName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Kopie von AIndex mit den geplanten Units statt der gespeicherten; AIndex bleibt unverändert.</summary>
function OverlayOf(const AIndex: ISymbolIndex; const APlanned: TArray<TPlannedUnit>): ISymbolIndex;
var
  mUnit: TUnitIndex;
  mPlanned: TPlannedUnit;
begin
  Result := TSymbolIndex.Create;
  for mUnit in AIndex.Units do
  begin
    if not IsPlanned(APlanned, mUnit.FileName) then
    begin
      Result.AddUnit(mUnit);
    end;
  end;
  for mPlanned in APlanned do
  begin
    Result.AddUnit(mPlanned.After);
  end;
end;

function UsesUnit(const AUnit: TUnitIndex; const AUnitName: string): Boolean;
var
  mName: string;
begin
  for mName in AUnit.InterfaceUses + AUnit.ImplementationUses do
  begin
    if SameText(mName, AUnitName) or EndsText('.' + mName, AUnitName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Nicht geänderte Projekt-Units, die eine Unit mit geänderten Deklarationen einbinden.</summary>
function DependentsOf(const AIndex: ISymbolIndex; const APlanned: TArray<TPlannedUnit>;
  const AChanges: TArray<TDeclarationChange>): TArray<TDependent>;
var
  mUnit: TUnitIndex;
  mChange: TDeclarationChange;
  mDependent: TDependent;
begin
  Result := nil;
  for mUnit in AIndex.Units do
  begin
    if mUnit.Library_ or IsPlanned(APlanned, mUnit.FileName) then
    begin
      Continue;
    end;
    mDependent.FileName := mUnit.FileName;
    mDependent.Changes := nil;
    for mChange in AChanges do
    begin
      if UsesUnit(mUnit, mChange.UnitName) then
      begin
        mDependent.Changes := mDependent.Changes + [mChange];
      end;
    end;
    if Length(mDependent.Changes) > 0 then
    begin
      Result := Result + [mDependent];
    end;
  end;
end;

function HasRemoved(const AChanges: TArray<TDeclarationChange>): Boolean;
var
  mChange: TDeclarationChange;
begin
  for mChange in AChanges do
  begin
    if mChange.Kind = TChangeKind.Removed then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Trägt zu jeder Stelle den Quelltext ihrer Zeile ein.</summary>
procedure AddCode(var ASites: TArray<TSite>; const AText: string);
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := TTextLines.SplitLines(AText);
  for mIndex := 0 to High(ASites) do
  begin
    ASites[mIndex].Code := Trim(TTextLines.LineAt(mLines, ASites[mIndex].Line - 1));
  end;
end;

/// <summary>Stellen eines Verwenders: Aufrufe und Verwendungen geänderter Signaturen, Overrides und nicht mehr
/// auflösbare entfernte Deklarationen über ATools (die Überlagerung).</summary>
function DependentSites(ATools: TMcpCodeTools; const AIndex: ISymbolIndex; const AText: string;
  const ADependent: TDependent): TArray<TSite>;
var
  mName: TUnresolvedName;
  mChange: TDeclarationChange;
  mUnit: TUnitIndex;
begin
  Result := UseSites(ADependent.FileName, CodeTokens(AText), ADependent.Changes);
  if AIndex.FindFile(ADependent.FileName, mUnit) then
  begin
    Result := Result + OverrideSites(mUnit, ADependent.Changes);
  end;
  if HasRemoved(ADependent.Changes) then
  begin
    for mName in ATools.UnresolvedNames(ADependent.FileName, AText) do
    begin
      if RemovedNamed(ADependent.Changes, mName.Name, mChange) then
      begin
        Result := Result + [SiteOf(ADependent.FileName, mName.Range.StartPos.Line + 1,
          cTexts[TChangeCheckText.RemovedUse].Fmt([mName.Name, mChange.UnitName]))];
      end;
    end;
  end;
  AddCode(Result, AText);
end;

/// <summary>Grund, die Prüfung der Verwender zu beenden, mit der Zahl der übrigen; '' = weiter.</summary>
function StopReason(const ARequest: TMcpChangeCheckRequest; const AWatch: TStopwatch; AChecked, ATotal: Integer):
  string;
begin
  Result := '';
  if Assigned(ARequest.Cancelled) and ARequest.Cancelled() then
  begin
    Result := cTexts[TChangeCheckText.Cancelled].Fmt([ATotal - AChecked]);
  end
  else if (ARequest.TimeoutMs > 0) and (AWatch.ElapsedMilliseconds >= ARequest.TimeoutMs) then
  begin
    Result := cTexts[TChangeCheckText.TimeLimit].Fmt([ARequest.TimeoutMs, ATotal - AChecked]);
  end
  else if AChecked >= cMaxDependents then
  begin
    Result := cTexts[TChangeCheckText.MoreDependents].Fmt([cMaxDependents, ATotal - AChecked]);
  end;
end;

/// <summary>Kopf der Deklaration; ohne gespeicherten Kopf Name und Typ.</summary>
function HeadOf(const ASymbol: TIndexSymbol): string;
begin
  Result := ASymbol.Signature;
  if Result = '' then
  begin
    Result := ASymbol.QualifiedName + ': ' + ASymbol.TypeName;
  end;
end;

function AllChanges(const APlanned: TArray<TPlannedUnit>): TArray<TDeclarationChange>;
var
  mPlanned: TPlannedUnit;
begin
  Result := nil;
  for mPlanned in APlanned do
  begin
    if mPlanned.HasBefore then
    begin
      Result := Result + ChangesOf(mPlanned.Before, mPlanned.After);
    end;
  end;
end;

procedure AddChanges(ALines: TStrings; const AChanges: TArray<TDeclarationChange>);
var
  mChange: TDeclarationChange;
begin
  ALines.Add('');
  if Length(AChanges) = 0 then
  begin
    ALines.Add(cTexts[TChangeCheckText.NoDeclarationChanges].Text);
    Exit;
  end;
  ALines.Add(cTexts[TChangeCheckText.DeclarationChanges].Fmt([Length(AChanges)]));
  for mChange in AChanges do
  begin
    if mChange.Kind = TChangeKind.Removed then
    begin
      ALines.Add(cTexts[TChangeCheckText.Removed].Fmt([mChange.UnitName, mChange.Before.QualifiedName]));
    end
    else
    begin
      ALines.Add(cTexts[TChangeCheckText.Changed].Fmt([mChange.UnitName, HeadOf(mChange.Before),
        HeadOf(mChange.After)]));
    end;
  end;
end;

procedure AddSites(ALines: TStrings; const ARoot: string; AChecked: Integer; const ASites: TArray<TSite>);
var
  mIndex: Integer;
begin
  ALines.Add('');
  if Length(ASites) = 0 then
  begin
    ALines.Add(cTexts[TChangeCheckText.DependentsClean].Fmt([AChecked]));
    Exit;
  end;
  ALines.Add(cTexts[TChangeCheckText.DependentsFound].Fmt([AChecked, Length(ASites)]));
  for mIndex := 0 to High(ASites) do
  begin
    if mIndex >= cMaxSites then
    begin
      ALines.Add(cTexts[TChangeCheckText.MoreSites].Fmt([Length(ASites) - cMaxSites]));
      Break;
    end;
    ALines.Add(Format('  %s(%d): %s – %s', [TTextNames.RelativeTo(ARoot, ASites[mIndex].FileName), ASites[mIndex].Line,
      ASites[mIndex].Code, ASites[mIndex].Message]));
  end;
  ALines.Add(cTexts[TChangeCheckText.SameNames].Text);
end;

/// <summary>Prüft die Verwender der geänderten Deklarationen bis zum Zeitlimit, zum Abbruch oder zur Höchstzahl
/// und hängt die Stellen an ALines.</summary>
procedure AddDependents(ALines: TStrings; ATools: TMcpCodeTools; const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const APlanned: TArray<TPlannedUnit>;
  const AChanges: TArray<TDeclarationChange>; const ARequest: TMcpChangeCheckRequest; const ARoot: string);
var
  mDependents: TArray<TDependent>;
  mSites: TArray<TSite>;
  mWatch: TStopwatch;
  mChecked: Integer;
  mText, mStop: string;
begin
  mDependents := DependentsOf(AIndex, APlanned, AChanges);
  mWatch := TStopwatch.StartNew;
  mSites := nil;
  mChecked := 0;
  mStop := '';
  while mChecked < Length(mDependents) do
  begin
    mStop := StopReason(ARequest, mWatch, mChecked, Length(mDependents));
    if mStop <> '' then
    begin
      Break;
    end;
    if AReadText(mDependents[mChecked].FileName, mText) then
    begin
      mSites := mSites + DependentSites(ATools, AIndex, mText, mDependents[mChecked]);
    end;
    Inc(mChecked);
  end;
  AddSites(ALines, ARoot, mChecked, mSites);
  if mStop <> '' then
  begin
    ALines.Add(mStop);
  end;
end;

function TMcpChangeCheck.Run(const AScope: TMcpRuleScope; const ARequest: TMcpChangeCheckRequest): string;
var
  mPlanned: TArray<TPlannedUnit>;
  mPlannedUnit: TPlannedUnit;
  mTools: TMcpCodeTools;
  mLines: TStringList;
  mChanges: TArray<TDeclarationChange>;
begin
  mPlanned := PlannedUnits(FCode, FIndex, FReadText, ARequest.Files);
  mTools := FCode.OverIndex(OverlayOf(FIndex, mPlanned));
  mLines := TStringList.Create;
  try
    mLines.Add(cTexts[TChangeCheckText.Header].Fmt([Length(mPlanned)]));
    for mPlannedUnit in mPlanned do
    begin
      mLines.Add('');
      mLines.Add(mTools.CheckCode(AScope, mPlannedUnit.FileName, mPlannedUnit.Text, 0, 0));
    end;
    mChanges := AllChanges(mPlanned);
    AddChanges(mLines, mChanges);
    if not ARequest.Dependents then
    begin
      mLines.Add(cTexts[TChangeCheckText.DependentsOff].Text);
    end
    else if Length(mChanges) > 0 then
    begin
      AddDependents(mLines, mTools, FIndex, FReadText, mPlanned, mChanges, ARequest, AScope.Root);
    end;
    Result := TrimRight(mLines.Text);
  finally
    mLines.Free;
    mTools.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.ChangeCheck', cTexts);

end.
