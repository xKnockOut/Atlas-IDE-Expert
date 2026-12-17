/// <summary>Liest die XML-Ausgabe von dcc (--doc) einer Unit (#2996) als Liste der Deklarationen.</summary>
/// <remarks>
/// Liest die XML-Ausgabe von dcc (--doc, DCC_OutputXMLDocumentation) einer Unit (#2996). Die Machbarkeitsprobe
/// (Tools/Probe-CompilerXml.ps1, Delphi 13) zeigte: Das ist kein Auszug der Doku-Kommentare, sondern eine
/// Deklarationsliste. Wurzel &lt;namespace name="Unit" platform="Win32"&gt;, darunter je Deklaration ein Element:
///   &lt;const name type file line&gt;&lt;value&gt;..&lt;/value&gt;&lt;/const&gt;        Konstante (auch die Werte
///   einer Aufzählung)
///   &lt;enum name file line&gt;&lt;element name value file line/&gt;&lt;/enum&gt; Aufzählung
///   &lt;set name type .../&gt;, &lt;anonMethod name .../&gt;                Mengen und Methodenreferenzen
///   &lt;struct name size .../&gt;, &lt;class name symflags .../&gt;,        Record, Klasse (Interface), Klassenhelfer;
///   darin
///   &lt;helper name for .../&gt;                                      &lt;ancestor/&gt;, &lt;members&gt; oder die
///   Mitglieder direkt
///   &lt;field name type visibility offset size variant/&gt;, &lt;property name read write type visibility/&gt;
///   &lt;procedure|function name visibility procflags symflags&gt;     mit &lt;parameters&gt;&lt;parameter name type
///   paramflags/&gt;
///     und bei function &lt;retval type/&gt;
/// &lt;methodref/&gt; und &lt;propertyref/&gt; sind vom Vorfahren geerbte Mitglieder und gehören nicht zur Unit.
/// symflags nennt deprecated, platform, experimental (ohne den Text hinter deprecated). Die Unit liest tolerant:
/// Unbekannte Elemente und Attribute werden übersprungen, damit ein anderes Delphi mit zusätzlichen Angaben nicht
/// stört. Frei von Windows, damit gespeicherte XML-Dateien unter Linux gelesen werden können.</remarks>
unit Atlas.Common.Index.Verification.Doc;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  TCompilerSymbolKind = (ClassType, RecordType, EnumType, SetOrReference, HelperType, Constant, EnumMember, Field,
    Property_, Routine);

  TCompilerSymbol = record
    Name: string;
    /// <summary>Umgebender Typ (bei verschachtelten Typen der innerste); '' auf Unit-Ebene.</summary>
    Container: string;
    Kind: TCompilerSymbolKind;
    /// <summary>Sichtbarkeit; nur gültig mit HasVisibility.</summary>
    Visibility: TIndexVisibility;
    HasVisibility: Boolean;
    TypeName: string;
    /// <summary>Typen der Parameter in Reihenfolge; nur bei Routinen.</summary>
    ParamTypes: TArray<string>;
    /// <summary>Hinweise aus symflags in Kleinschreibung: deprecated, platform, experimental.</summary>
    Notes: TArray<string>;
    Line: Integer;
  end;

  TCompilerUnit = record
    UnitName: string;
    Platform_: string;
    Symbols: TArray<TCompilerSymbol>;
  end;

  TCompilerDoc = class
  public
    /// <summary>Liest den Text einer .xml-Datei von dcc --doc. Wirft EXmlError bei fehlerhaftem XML; eine andere
    /// Wurzel als namespace gibt eine Unit ohne Namen zurück.</summary>
    class function Parse(const AText: string): TCompilerUnit; static;
    /// <summary>"class private" → StrictPrivate; False bei unbekanntem Text.</summary>
    class function ParseVisibility(const AText: string; out AVisibility: TIndexVisibility): Boolean; static;
    /// <summary>Ohne Typparameter-Marke: TProbeBox`1 → TProbeBox.</summary>
    class function PlainName(const AName: string): string; static;
  end;

implementation

uses
  System.Classes,
  Atlas.Common.Projects.Xml;

type
  TDocReader = class
  strict private
    FSymbols: TList<TCompilerSymbol>;
    FEnums: TStringList;
    function NewSymbol(AElement: TXmlElement; AKind: TCompilerSymbolKind; const AContainer: string): TCompilerSymbol;
    procedure AddRoutine(AElement: TXmlElement; const AContainer: string);
    procedure AddEnum(AElement: TXmlElement);
    procedure AddConstant(AElement: TXmlElement);
    procedure AddMembers(AElement: TXmlElement; const AContainer: string);
    procedure AddType(AElement: TXmlElement; AKind: TCompilerSymbolKind);
    procedure CollectEnums(ARoot: TXmlElement);
  public
    constructor Create;
    destructor Destroy; override;
    function Read(ARoot: TXmlElement): TArray<TCompilerSymbol>;
  end;

function SplitFlags(const AText: string): TArray<string>;
var
  mParts: TArray<string>;
  mPart: string;
  mList: TList<string>;
begin
  mList := TList<string>.Create;
  try
    mParts := LowerCase(Trim(AText)).Split([' ', ',', ';']);
    for mPart in mParts do
    begin
      if mPart <> '' then
      begin
        mList.Add(mPart);
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function HintsOf(const AFlags: TArray<string>): TArray<string>;
const
  cHints: array[0..2] of string = ('deprecated', 'platform', 'experimental');
var
  mFlag, mHint: string;
  mList: TList<string>;
begin
  mList := TList<string>.Create;
  try
    for mHint in cHints do
    begin
      for mFlag in AFlags do
      begin
        if mFlag = mHint then
        begin
          mList.Add(mHint);
          Break;
        end;
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TCompilerDoc.PlainName(const AName: string): string;
var
  mTick: Integer;
begin
  mTick := Pos('`', AName);
  if mTick > 0 then
  begin
    Result := Copy(AName, 1, mTick - 1);
  end
  else
  begin
    Result := AName;
  end;
end;

class function TCompilerDoc.ParseVisibility(const AText: string; out AVisibility: TIndexVisibility): Boolean;
const
  cNames: array[TIndexVisibility] of string = ('public', 'published', 'protected', 'class protected', 'private',
    'class private');
var
  mText: string;
  mVisibility: TIndexVisibility;
begin
  Result := False;
  AVisibility := TIndexVisibility.Public;
  mText := LowerCase(Trim(AText));
  if mText = 'strict private' then
  begin
    mText := 'class private';
  end
  else if mText = 'strict protected' then
  begin
    mText := 'class protected';
  end;
  for mVisibility := Low(TIndexVisibility) to High(TIndexVisibility) do
  begin
    if cNames[mVisibility] = mText then
    begin
      AVisibility := mVisibility;
      Exit(True);
    end;
  end;
end;

constructor TDocReader.Create;
begin
  inherited Create;
  FSymbols := TList<TCompilerSymbol>.Create;
  FEnums := TStringList.Create;
  FEnums.CaseSensitive := False;
end;

destructor TDocReader.Destroy;
begin
  FEnums.Free;
  FSymbols.Free;
  inherited Destroy;
end;

function TDocReader.NewSymbol(AElement: TXmlElement; AKind: TCompilerSymbolKind;
  const AContainer: string): TCompilerSymbol;
begin
  Result := Default(TCompilerSymbol);
  Result.Name := TCompilerDoc.PlainName(AElement.Attribute('name'));
  Result.Container := TCompilerDoc.PlainName(AContainer);
  Result.Kind := AKind;
  Result.TypeName := AElement.Attribute('type');
  Result.Line := StrToIntDef(AElement.Attribute('line'), 0);
  Result.HasVisibility := TCompilerDoc.ParseVisibility(AElement.Attribute('visibility'), Result.Visibility);
  Result.Notes := HintsOf(SplitFlags(AElement.Attribute('symflags')));
end;

procedure TDocReader.CollectEnums(ARoot: TXmlElement);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ARoot.ChildCount - 1 do
  begin
    if ARoot[mIndex].Name = 'enum' then
    begin
      FEnums.Add(TCompilerDoc.PlainName(ARoot[mIndex].Attribute('name')));
    end;
  end;
end;

procedure TDocReader.AddRoutine(AElement: TXmlElement; const AContainer: string);
var
  mSymbol: TCompilerSymbol;
  mParams: TXmlElement;
  mTypes: TList<string>;
  mIndex: Integer;
begin
  mSymbol := NewSymbol(AElement, TCompilerSymbolKind.Routine, AContainer);
  mParams := AElement.Find('parameters');
  mTypes := TList<string>.Create;
  try
    if mParams <> nil then
    begin
      for mIndex := 0 to mParams.ChildCount - 1 do
      begin
        if mParams[mIndex].Name = 'parameter' then
        begin
          mTypes.Add(mParams[mIndex].Attribute('type'));
        end;
      end;
    end;
    mSymbol.ParamTypes := mTypes.ToArray;
  finally
    mTypes.Free;
  end;
  if AElement.Find('retval') <> nil then
  begin
    mSymbol.TypeName := AElement.Find('retval').Attribute('type');
  end;
  FSymbols.Add(mSymbol);
end;

procedure TDocReader.AddEnum(AElement: TXmlElement);
var
  mName: string;
  mIndex: Integer;
  mMember: TCompilerSymbol;
begin
  FSymbols.Add(NewSymbol(AElement, TCompilerSymbolKind.EnumType, ''));
  mName := TCompilerDoc.PlainName(AElement.Attribute('name'));
  for mIndex := 0 to AElement.ChildCount - 1 do
  begin
    if AElement[mIndex].Name = 'element' then
    begin
      mMember := NewSymbol(AElement[mIndex], TCompilerSymbolKind.EnumMember, mName);
      mMember.TypeName := mName;
      FSymbols.Add(mMember);
    end;
  end;
end;

procedure TDocReader.AddConstant(AElement: TXmlElement);
var
  mSymbol: TCompilerSymbol;
  mValue: TXmlElement;
begin
  mSymbol := NewSymbol(AElement, TCompilerSymbolKind.Constant, '');
  mValue := AElement.Find('value');
  if (FEnums.IndexOf(TCompilerDoc.PlainName(mSymbol.TypeName)) >= 0) and (mValue <> nil) and
    SameText(Trim(mValue.Text), mSymbol.Name) then
  begin
    // Wert einer Aufzählung, den dcc zusätzlich als Konstante des Typs ausgibt
    mSymbol.Kind := TCompilerSymbolKind.EnumMember;
    mSymbol.Container := TCompilerDoc.PlainName(mSymbol.TypeName);
  end;
  FSymbols.Add(mSymbol);
end;

procedure TDocReader.AddMembers(AElement: TXmlElement; const AContainer: string);
var
  mIndex: Integer;
  mChild: TXmlElement;
begin
  for mIndex := 0 to AElement.ChildCount - 1 do
  begin
    mChild := AElement[mIndex];
    if mChild.Name = 'members' then
    begin
      AddMembers(mChild, AContainer);
    end
    else if mChild.Name = 'field' then
    begin
      FSymbols.Add(NewSymbol(mChild, TCompilerSymbolKind.Field, AContainer));
    end
    else if mChild.Name = 'property' then
    begin
      FSymbols.Add(NewSymbol(mChild, TCompilerSymbolKind.Property_, AContainer));
    end
    else if (mChild.Name = 'procedure') or (mChild.Name = 'function') then
    begin
      AddRoutine(mChild, AContainer);
    end;
  end;
end;

procedure TDocReader.AddType(AElement: TXmlElement; AKind: TCompilerSymbolKind);
begin
  FSymbols.Add(NewSymbol(AElement, AKind, ''));
  AddMembers(AElement, AElement.Attribute('name'));
end;

function TDocReader.Read(ARoot: TXmlElement): TArray<TCompilerSymbol>;
var
  mIndex: Integer;
  mChild: TXmlElement;
begin
  CollectEnums(ARoot);
  for mIndex := 0 to ARoot.ChildCount - 1 do
  begin
    mChild := ARoot[mIndex];
    if mChild.Name = 'const' then
    begin
      AddConstant(mChild);
    end
    else if mChild.Name = 'enum' then
    begin
      AddEnum(mChild);
    end
    else if (mChild.Name = 'set') or (mChild.Name = 'anonMethod') then
    begin
      FSymbols.Add(NewSymbol(mChild, TCompilerSymbolKind.SetOrReference, ''));
    end
    else if mChild.Name = 'struct' then
    begin
      AddType(mChild, TCompilerSymbolKind.RecordType);
    end
    else if mChild.Name = 'class' then
    begin
      AddType(mChild, TCompilerSymbolKind.ClassType);
    end
    else if mChild.Name = 'helper' then
    begin
      AddType(mChild, TCompilerSymbolKind.HelperType);
    end
    else if (mChild.Name = 'procedure') or (mChild.Name = 'function') then
    begin
      AddRoutine(mChild, '');
    end;
  end;
  Result := FSymbols.ToArray;
end;

class function TCompilerDoc.Parse(const AText: string): TCompilerUnit;
var
  mRoot: TXmlElement;
  mReader: TDocReader;
begin
  Result := Default(TCompilerUnit);
  mRoot := TXmlReader.Parse(AText);
  try
    if mRoot.Name <> 'namespace' then
    begin
      Exit;
    end;
    Result.UnitName := mRoot.Attribute('name');
    Result.Platform_ := mRoot.Attribute('platform');
    mReader := TDocReader.Create;
    try
      Result.Symbols := mReader.Read(mRoot);
    finally
      mReader.Free;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
