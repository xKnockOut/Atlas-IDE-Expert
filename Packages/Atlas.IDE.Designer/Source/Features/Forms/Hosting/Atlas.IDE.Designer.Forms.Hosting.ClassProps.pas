/// <summary>Veröffentlichte Eigenschaften je Klasse für Takte, die alle Komponenten eines Formulars lesen.</summary>
/// <remarks>
/// Veröffentlichte Eigenschaften je Klasse für Takte, die alle Komponenten
/// eines Formulars lesen (Atlas-Struktur #609, Datenbindung #610), ohne VCL
/// und Windows.
/// - Ein Formular hat oft tausende Komponenten, aber nur wenige Klassen.
///   GetPropList bzw. GetPropInfo je Komponente legte in jedem Takt die ganze
///   Eigenschaftsliste an bzw. suchte sie nach Namen ab; hier geschieht das
///   einmal je Klasse.
/// - Chain: Klasse und Vorfahren bis TPersistent (ausschließlich).
/// - ComponentRefs: veröffentlichte Eigenschaften, deren Typ eine Komponente
///   ist (PopupMenu, DataSource, Images …); Referenced liest ihre Werte ohne
///   Unterkomponenten (EditLabel …).
/// - Named: die beim Anlegen genannten Eigenschaften (nil, wo die Klasse sie
///   nicht hat), in der Reihenfolge der Namen.
/// - Nur für einen Durchlauf anlegen und danach freigeben: Die Einträge zeigen
///   in die RTTI des Packages der Klasse. Wird es zwischen zwei Takten entladen
///   (Komponenten-Package neu übersetzt), zeigten gemerkte Einträge in fremden
///   Speicher, und eine neue Klasse kann an derselben Adresse liegen.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.ClassProps;

interface

uses
  System.Classes,
  System.TypInfo,
  System.Generics.Collections;

type
  /// <summary>Verweis einer Komponente: Name der Eigenschaft und Ziel (nil, wenn leer).</summary>
  TAtlasComponentRef = record
    Name: string;
    Target: TComponent;
  end;

  TAtlasDesignerClassProps = class
  private
    FNames: TArray<string>;
    FChains: TDictionary<TClass, TArray<string>>;
    FRefs: TDictionary<TClass, TArray<PPropInfo>>;
    FNamed: TDictionary<TClass, TArray<PPropInfo>>;
  public
    /// <summary>ANames: Eigenschaften für Named.</summary>
    constructor Create(const ANames: TArray<string>);
    destructor Destroy; override;
    /// <summary>Klasse und Vorfahren bis TPersistent (ausschließlich), die Klasse zuerst; ungemerkt.</summary>
    class function ChainOf(AClass: TClass): TArray<string>; static;
    /// <summary>ChainOf, je Klasse einmal ermittelt.</summary>
    function Chain(AClass: TClass): TArray<string>;
    /// <summary>Veröffentlichte Eigenschaften vom Typ einer Komponente, je Klasse einmal ermittelt.</summary>
    function ComponentRefs(AClass: TClass): TArray<PPropInfo>;
    /// <summary>Werte der ComponentRefs von AComponent ohne Unterkomponenten; leere Verweise mit nil.</summary>
    function Referenced(AComponent: TComponent): TArray<TAtlasComponentRef>;
    /// <summary>Die beim Anlegen genannten Eigenschaften (nil ohne sie), je Klasse einmal ermittelt.</summary>
    function Named(AClass: TClass): TArray<PPropInfo>;
  end;

implementation

{ Hilfen }

/// <summary>Klasse des Typs einer Objekt-Eigenschaft.</summary>
function PropClass(AProp: PPropInfo): TClass;
begin
{$IFDEF FPC}
  Result := GetTypeData(AProp^.PropType)^.ClassType;
{$ELSE}
  Result := GetTypeData(AProp^.PropType^)^.ClassType;
{$ENDIF}
end;

function RefsOf(AClass: TClass): TArray<PPropInfo>;
var
  mList: PPropList;
  mCount, mIndex, mFound: Integer;
  mProp: PPropInfo;
begin
  Result := nil;
  mCount := GetPropList(AClass.ClassInfo, mList);
  if mCount <= 0 then
  begin
    Exit;
  end;
  try
    SetLength(Result, mCount);
    mFound := 0;
    for mIndex := 0 to mCount - 1 do
    begin
      mProp := mList^[mIndex];
      if (mProp^.PropType^.Kind = tkClass) and PropClass(mProp).InheritsFrom(TComponent) then
      begin
        Result[mFound] := mProp;
        Inc(mFound);
      end;
    end;
    SetLength(Result, mFound);
  finally
    FreeMem(mList);
  end;
end;

{ TAtlasDesignerClassProps }

constructor TAtlasDesignerClassProps.Create(const ANames: TArray<string>);
begin
  inherited Create;
  FNames := Copy(ANames);
  FChains := TDictionary<TClass, TArray<string>>.Create;
  FRefs := TDictionary<TClass, TArray<PPropInfo>>.Create;
  FNamed := TDictionary<TClass, TArray<PPropInfo>>.Create;
end;

destructor TAtlasDesignerClassProps.Destroy;
begin
  FNamed.Free;
  FRefs.Free;
  FChains.Free;
  FNames := nil;
  inherited Destroy;
end;

class function TAtlasDesignerClassProps.ChainOf(AClass: TClass): TArray<string>;
var
  mClass: TClass;
  mCount: Integer;
begin
  Result := nil;
  mCount := 0;
  mClass := AClass;
  while (mClass <> nil) and (mClass <> TPersistent) do
  begin
    Inc(mCount);
    mClass := mClass.ClassParent;
  end;
  SetLength(Result, mCount);
  mCount := 0;
  mClass := AClass;
  while (mClass <> nil) and (mClass <> TPersistent) do
  begin
    Result[mCount] := mClass.ClassName;
    Inc(mCount);
    mClass := mClass.ClassParent;
  end;
end;

function TAtlasDesignerClassProps.Chain(AClass: TClass): TArray<string>;
var
  mChain: TArray<string>;
begin
  if not FChains.TryGetValue(AClass, mChain) then
  begin
    mChain := ChainOf(AClass);
    FChains.Add(AClass, mChain);
  end;
  Result := mChain;
end;

function TAtlasDesignerClassProps.ComponentRefs(AClass: TClass): TArray<PPropInfo>;
var
  mRefs: TArray<PPropInfo>;
begin
  if not FRefs.TryGetValue(AClass, mRefs) then
  begin
    mRefs := RefsOf(AClass);
    FRefs.Add(AClass, mRefs);
  end;
  Result := mRefs;
end;

function TAtlasDesignerClassProps.Referenced(AComponent: TComponent): TArray<TAtlasComponentRef>;
var
  mProps: TArray<PPropInfo>;
  mIndex, mCount: Integer;
  mValue: TObject;
begin
  Result := nil;
  mProps := ComponentRefs(AComponent.ClassType);
  SetLength(Result, Length(mProps));
  mCount := 0;
  for mIndex := 0 to High(mProps) do
  begin
    mValue := GetObjectProp(AComponent, mProps[mIndex]);
    if (mValue = nil) or not (csSubComponent in TComponent(mValue).ComponentStyle) then
    begin
      Result[mCount].Name := string(mProps[mIndex]^.Name);
      Result[mCount].Target := TComponent(mValue);
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasDesignerClassProps.Named(AClass: TClass): TArray<PPropInfo>;
var
  mProps: TArray<PPropInfo>;
  mIndex: Integer;
begin
  if not FNamed.TryGetValue(AClass, mProps) then
  begin
    mProps := nil;
    SetLength(mProps, Length(FNames));
    for mIndex := 0 to High(FNames) do
    begin
      mProps[mIndex] := GetPropInfo(AClass, FNames[mIndex]);
    end;
    FNamed.Add(AClass, mProps);
  end;
  Result := mProps;
end;

end.
