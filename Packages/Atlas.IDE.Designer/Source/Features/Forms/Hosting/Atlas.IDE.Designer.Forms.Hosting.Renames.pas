/// <summary>Erkennt umbenannte Komponenten eines Formulars.</summary>
/// <remarks>Merkt je Komponente Zeiger, Klasse und Namen; die gemerkten Zeiger werden nur verglichen, nie
/// benutzt.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Renames;

interface

uses
  System.Classes;

type
  /// <summary>Umbenannte Komponente: alter und neuer Name.</summary>
  TAtlasRename = record
    OldName: string;
    NewName: string;
  end;

  /// <summary>Namen der Komponenten eines Formulars zu einem Zeitpunkt.</summary>
  TAtlasKnownNames = record
  private type
    TItem = record
      Component: Pointer;
      ComponentClass: TClass;
      Name: string;
    end;
  private
    FRoot: Pointer;
    FItems: TArray<TItem>;
  public
    /// <summary>Merkt die Komponenten, die ARoot gehören; nil = nichts merken.</summary>
    class function Take(ARoot: TComponent): TAtlasKnownNames; static;
    /// <summary>Seit Take umbenannte Komponenten von ARoot; leer bei einem anderen Formular.</summary>
    function Renamed(ARoot: TComponent): TArray<TAtlasRename>;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

{ TAtlasKnownNames }

class function TAtlasKnownNames.Take(ARoot: TComponent): TAtlasKnownNames;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasKnownNames);
  if ARoot = nil then
  begin
    Exit;
  end;
  Result.FRoot := ARoot;
  SetLength(Result.FItems, ARoot.ComponentCount);
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    Result.FItems[mIndex].Component := ARoot.Components[mIndex];
    Result.FItems[mIndex].ComponentClass := ARoot.Components[mIndex].ClassType;
    Result.FItems[mIndex].Name := ARoot.Components[mIndex].Name;
  end;
end;

function TAtlasKnownNames.Renamed(ARoot: TComponent): TArray<TAtlasRename>;
var
  mKnown: TDictionary<Pointer, TItem>;
  mItem: TItem;
  mIndex: Integer;
  mComponent: TComponent;
  mRename: TAtlasRename;
begin
  Result := nil;
  if (ARoot = nil) or (Pointer(ARoot) <> FRoot) then
  begin
    Exit;
  end;
  mKnown := TDictionary<Pointer, TItem>.Create(Length(FItems));
  try
    for mItem in FItems do
    begin
      mKnown.AddOrSetValue(mItem.Component, mItem);
    end;
    for mIndex := 0 to ARoot.ComponentCount - 1 do
    begin
      mComponent := ARoot.Components[mIndex];
      if mKnown.TryGetValue(mComponent, mItem) and (mItem.ComponentClass = mComponent.ClassType) and
        (mItem.Name <> '') and not SameText(mItem.Name, mComponent.Name) then
      begin
        mRename.OldName := mItem.Name;
        mRename.NewName := mComponent.Name;
        Result := Result + [mRename];
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

end.
