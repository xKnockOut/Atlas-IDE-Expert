/// <summary>Contract des Framework-Features Dfm (#44): Baum einer Text-DFM bzw. -FMX mit Positionen wie im
/// LSP.</summary>
/// <remarks>Positionen wie im LSP: Zeile und Spalte ab 0, Spalte in UTF-16-Codeeinheiten.</remarks>
unit Atlas.Common.Dfm.Contract;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>object, inherited, inline oder ein Eintrag einer Collection (item).</summary>
  TDfmObjectKind = (Object_, Inherited_, Inline_, Item);
  {$SCOPEDENUMS OFF}

  TDfmProperty = record
    /// <summary>Name wie in der Datei, auch mit Punkten (Font.Name).</summary>
    Name: string;
    /// <summary>Wert als Quelltext, bei mehrzeiligen Werten mit Zeilenumbrüchen.</summary>
    Value: string;
    NameRange: TTextRange;
    ValueRange: TTextRange;
    /// <summary>Ereignis wie OnClick = Button1Click oder BeforePost = TabelleBeforePost (Datenmengen haben
    /// Ereignisse ohne On, #856): Wert ist ein Methodenname.</summary>
    function IsEvent: Boolean;
    /// <summary>Name einer Ereignis-Eigenschaft: On, Before oder After, dann ein Großbuchstabe.</summary>
    class function IsEventName(const AName: string): Boolean; static;
  end;

  TDfmObject = class
  private
    FChildren: TObjectList<TDfmObject>;
  public
    Kind: TDfmObjectKind;
    /// <summary>Komponentenname; '' bei "object TFoo" ohne Namen und bei Collection-Einträgen.</summary>
    Name: string;
    /// <summary>Klassenname wie TButton; '' bei Collection-Einträgen.</summary>
    TypeName: string;
    NameRange: TTextRange;
    TypeRange: TTextRange;
    /// <summary>Vom Schlüsselwort bis zum zugehörigen end.</summary>
    Range: TTextRange;
    Properties: TArray<TDfmProperty>;
    /// <summary>Legt die leere Liste Children an; sie besitzt die Kindobjekte.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Dieses Objekt oder das erste darunter (Tiefensuche) mit dem Namen AName; nil ohne.</summary>
    function FindNamed(const AName: string): TDfmObject;
    /// <summary>Name für Meldungen; item bei Collection-Einträgen, die keinen Namen haben.</summary>
    function DisplayName: string;
    /// <summary>Unterobjekte in Dateireihenfolge; die Liste besitzt sie und gibt sie mit diesem Objekt frei.</summary>
    property Children: TObjectList<TDfmObject> read FChildren;
  end;

  TDfmError = record
    Position: TTextPosition;
    Message: string;
  end;

  TDfmDocument = class
  private
    FRoot: TDfmObject;
  public
    Errors: TArray<TDfmError>;
    destructor Destroy; override;
    /// <summary>Wurzelobjekt (das Formular); nil, wenn die Datei keines enthält.</summary>
    property Root: TDfmObject read FRoot write FRoot;
  end;

implementation

{ TDfmProperty }

function TDfmProperty.IsEvent: Boolean;
var
  mIndex: Integer;
begin
  // OnXyz, BeforeXyz oder AfterXyz mit einem Bezeichner als Wert.
  Result := IsEventName(Name) and (Value <> '') and CharInSet(Value[1], ['A'..'Z', 'a'..'z', '_']);
  if Result then
  begin
    for mIndex := 2 to Length(Value) do
    begin
      if not CharInSet(Value[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      begin
        Exit(False);
      end;
    end;
  end;
end;

class function TDfmProperty.IsEventName(const AName: string): Boolean;

  function Prefixed(const APrefix: string): Boolean;
  begin
    Result := (Length(AName) > Length(APrefix)) and SameText(Copy(AName, 1, Length(APrefix)), APrefix) and
      CharInSet(AName[Length(APrefix) + 1], ['A'..'Z']);
  end;

begin
  Result := Prefixed('On') or Prefixed('Before') or Prefixed('After');
end;

{ TDfmObject }

function TDfmObject.FindNamed(const AName: string): TDfmObject;
var
  mChild: TDfmObject;
begin
  if SameText(Name, AName) then
  begin
    Exit(Self);
  end;
  for mChild in Children do
  begin
    Result := mChild.FindNamed(AName);
    if Result <> nil then
    begin
      Exit;
    end;
  end;
  Result := nil;
end;

function TDfmObject.DisplayName: string;
begin
  Result := Name;
  if Kind = TDfmObjectKind.Item then
  begin
    Result := 'item';
  end;
end;

constructor TDfmObject.Create;
begin
  inherited Create;
  FChildren := TObjectList<TDfmObject>.Create(True);
end;

destructor TDfmObject.Destroy;
begin
  FChildren.Free;
  inherited;
end;

{ TDfmDocument }

destructor TDfmDocument.Destroy;
begin
  FRoot.Free;
  inherited;
end;

end.
