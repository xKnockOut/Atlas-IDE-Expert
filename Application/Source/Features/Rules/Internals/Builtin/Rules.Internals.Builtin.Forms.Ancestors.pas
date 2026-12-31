/// <summary>Formulardateien der Vorfahren einer Formularklasse für geerbte Formulare.</summary>
/// <remarks>
/// Formulardateien der Vorfahren einer Formularklasse (#3401; vorher in Rules.Internals.Builtin.Forms): Zu einem
/// geerbten Formular (inherited in der Formulardatei) liegt die Formulardatei des Vorfahren neben seiner Unit, oder der
/// Index nennt die Unit der Klasse. Die Kette läuft bis zu einem Formular ohne inherited, höchstens acht Stufen.
/// </remarks>
unit Rules.Internals.Builtin.Forms.Ancestors;

interface

uses
  Rules.Contract;

type
  /// <summary>Formulardatei eines Vorfahren: Klasse der Wurzel, Datei, Text und ob die Wurzel inherited ist.</summary>
  TAncestorForm = record
    FormClass: string;
    FileName: string;
    Text: string;
    IsInherited: Boolean;
  end;

  TFormAncestors = class
  private
    FContext: TRuleContext;
    /// <summary>Units, in denen der Index die Klasse AName deklariert, ohne Endung.</summary>
    function IndexedUnits(const AName: string): TArray<string>;
    /// <summary>Formulardatei ABase mit .dfm bzw. .fmx, deren Wurzel die Klasse AName ist.</summary>
    function FormOf(const ABase, AName: string; out AText, AFileName: string): Boolean;
    /// <summary>Formulardatei der Klasse AClassName: über den Index, sonst über die Units AUnits neben der
    /// Unit.</summary>
    function AncestorForm(const AClassName: string; const AUnits: TArray<string>; out AText, AFileName: string):
      Boolean;
    /// <summary>Vorfahr von AClassName aus dem Quelltext der Unit neben AFormFile ('' ohne); AUnits sind deren
    /// uses.</summary>
    function ParentInFile(const AClassName, AFormFile: string; out AUnits: TArray<string>): string;
    /// <summary>Formulardateien der Vorfahren von AClassName, der nächste zuerst.</summary>
    function Walk(const AClassName: string; const AUsedUnits: TArray<string>): TArray<TAncestorForm>;
  public
    /// <summary>Suche im Umfeld der Prüfung AContext.</summary>
    constructor Create(const AContext: TRuleContext);
    /// <summary>Formulardateien der Vorfahren von AClassName, der nächste zuerst; AUsedUnits sind die Units der
    /// uses-Klausel der geprüften Unit. Leer ohne ReadFile oder ohne gefundene Datei.</summary>
    class function Collect(const AContext: TRuleContext; const AClassName: string;
      const AUsedUnits: TArray<string>): TArray<TAncestorForm>; static;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.UsesClauses;

constructor TFormAncestors.Create(const AContext: TRuleContext);
begin
  inherited Create;
  FContext := AContext;
end;

class function TFormAncestors.Collect(const AContext: TRuleContext; const AClassName: string;
  const AUsedUnits: TArray<string>): TArray<TAncestorForm>;
var
  mAncestors: TFormAncestors;
begin
  mAncestors := TFormAncestors.Create(AContext);
  try
    Result := mAncestors.Walk(AClassName, AUsedUnits);
  finally
    mAncestors.Free;
  end;
end;

// Units, in denen der Index die Klasse AName deklariert, ohne Endung.
function TFormAncestors.IndexedUnits(const AName: string): TArray<string>;
var
  mLocation: TSymbolLocation;
begin
  Result := nil;
  if FContext.Index = nil then
  begin
    Exit;
  end;
  for mLocation in FContext.Index.FindSymbols(AName) do
  begin
    if (mLocation.Symbol.Kind = TIndexSymbolKind.ClassType) and (mLocation.Symbol.Container = '') then
    begin
      Result := Result + [ChangeFileExt(mLocation.FileName, '')];
    end;
  end;
end;

// Formulardatei ABase mit .dfm bzw. .fmx, deren Wurzel die Klasse AName ist.
function TFormAncestors.FormOf(const ABase, AName: string; out AText, AFileName: string): Boolean;
var
  mExtension: string;
  mData: TBytes;
  mFormat: TFileFormat;
  mParsed: TDfmDocument;
begin
  Result := False;
  AText := '';
  AFileName := '';
  for mExtension in TArray<string>.Create('.dfm', '.fmx') do
  begin
    if Result or not FContext.ReadFile(ABase + mExtension, mData) then
    begin
      Continue;
    end;
    AText := TFileEncoding.Decode(mData, mFormat);
    mParsed := TDfmParser.Parse(AText);
    try
      Result := (mParsed.Root <> nil) and SameText(mParsed.Root.TypeName, AName);
    finally
      mParsed.Free;
    end;
    if Result then
    begin
      AFileName := ABase + mExtension;
    end;
  end;
end;

// Formulardatei der Klasse AClassName: über den Index, sonst über die Units AUnits neben der Unit.
function TFormAncestors.AncestorForm(const AClassName: string; const AUnits: TArray<string>; out AText,
  AFileName: string):
  Boolean;
var
  mCandidates: TArray<string>;
  mCandidate, mName: string;
begin
  Result := False;
  AText := '';
  AFileName := '';
  if not Assigned(FContext.ReadFile) then
  begin
    Exit;
  end;
  mName := Copy(AClassName, LastDelimiter('.', AClassName) + 1, MaxInt);
  mCandidates := IndexedUnits(mName) + AUnits;
  for mCandidate in mCandidates do
  begin
    if FormOf(mCandidate, mName, AText, AFileName) then
    begin
      Exit(True);
    end;
  end;
end;

// Vorfahr von AClassName aus dem Quelltext der Unit neben AFormFile ('' ohne).
function TFormAncestors.ParentInFile(const AClassName, AFormFile: string;
  out AUnits: TArray<string>): string;
var
  mData: TBytes;
  mFormat_: TFileFormat;
  mText: string;
  mMatch: TMatch;
begin
  Result := '';
  AUnits := nil;
  if not FContext.ReadFile(ChangeFileExt(AFormFile, '.pas'), mData) then
  begin
    Exit;
  end;
  mText := TFileEncoding.Decode(mData, mFormat_);
  AUnits := TPascalUses.UsedUnitsOf(mText);
  mMatch := TRegEx.Match(mText, '\b' + AClassName + '\s*=\s*class\s*\(\s*([\w.]+)', [roIgnoreCase]);
  if mMatch.Success then
  begin
    Result := mMatch.Groups[1].Value;
  end;
end;

function TFormAncestors.Walk(const AClassName: string; const AUsedUnits: TArray<string>): TArray<TAncestorForm>;
var
  mParent: string;
  mUnits, mMore: TArray<string>;
  mLevel: Integer;
  mForm: TAncestorForm;
  mParsed: TDfmDocument;
begin
  Result := nil;
  mParent := AClassName;
  mUnits := AUsedUnits;
  for mLevel := 1 to 8 do
  begin
    mForm := Default(TAncestorForm);
    if not AncestorForm(mParent, mUnits, mForm.Text, mForm.FileName) then
    begin
      Exit;
    end;
    mParsed := TDfmParser.Parse(mForm.Text);
    try
      mForm.FormClass := mParsed.Root.TypeName;
      mForm.IsInherited := mParsed.Root.Kind = TDfmObjectKind.Inherited_;
    finally
      mParsed.Free;
    end;
    Result := Result + [mForm];
    if not mForm.IsInherited then
    begin
      Exit;
    end;
    mParent := ParentInFile(Copy(mParent, LastDelimiter('.', mParent) + 1, MaxInt), mForm.FileName, mMore);
    if mParent = '' then
    begin
      Exit;
    end;
    mUnits := mUnits + mMore;
  end;
end;

end.
