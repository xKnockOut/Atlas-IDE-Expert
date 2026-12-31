/// <summary>„Übertragen rückgängig“ des Eigenschaften-Pinsels: Werte vor dem Übertragen.</summary>
/// <remarks>Zwischen Übertragen und Rückgängig kann der Benutzer Komponenten löschen oder das Formular schließen und
/// neu öffnen. Handler werden deshalb mit ihrem Namen gemerkt, freigegebene Komponenten fallen heraus und werden
/// über ihren Namen neu gesucht.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.PaintUndo;

interface

uses
  System.Classes,
  System.TypInfo,
  Atlas.IDE.Designer.Forms.Contract;

type
  /// <summary>Wert einer Eigenschaft; gilt, solange Handler und Komponente dahinter leben.</summary>
  TAtlasPaintValue = record
    Kind: TTypeKind;
    Ordinal: Int64;
    Float: Extended;
    /// <summary>Text der Eigenschaft bzw. Inhalt eines TStrings.</summary>
    Text: string;
    Method: TMethod;
    Reference: TComponent;
    /// <summary>Wert der Eigenschaft AProp von AObject.</summary>
    class function Read(AObject: TObject; AProp: PPropInfo): TAtlasPaintValue; static;
    /// <summary>Schreibt den Wert in die Eigenschaft AProp von AObject.</summary>
    procedure Write(AObject: TObject; AProp: PPropInfo);
    /// <summary>Objekt und Eigenschaft hinter APath (Font.Style: Font und Style); False ohne.</summary>
    class function Resolve(AInstance: TObject; const APath: string; out AObject: TObject;
      out AProp: PPropInfo): Boolean; static;
  end;

  /// <summary>Gemerkter Wert der Eigenschaft Path von Component.</summary>
  TAtlasPaintOld = record
    Component: string;
    Path: string;
    Value: TAtlasPaintValue;
    /// <summary>Name des Handlers; '' ohne Handler oder bei unbekanntem Namen.</summary>
    Handler: string;
    /// <summary>Name der Komponente im Verweis; '' ohne Verweis oder bei einem anderen Formular.</summary>
    ReferenceName: string;
    /// <summary>Der Verweis zeigte auf eine Komponente.</summary>
    Referred: Boolean;
  end;

  TAtlasPaintUndo = class(TComponent)
  private
    FItems: TArray<TAtlasPaintOld>;
    /// <summary>Setzt Handler und Verweis in AItem auf den Stand von ASurface; False, wenn der alte Wert unbekannt ist.
    /// </summary>
    function Renew(const ASurface: IAtlasDesignSurface; AProp: PPropInfo; var AItem: TAtlasPaintOld): Boolean;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>Vergisst alle Werte.</summary>
    procedure Clear;
    /// <summary>Zahl der gemerkten Werte.</summary>
    function Count: Integer;
    /// <summary>Merkt den Wert von APath in ATarget, einer Komponente im Formular von ASurface.</summary>
    procedure Keep(const ASurface: IAtlasDesignSurface; ATarget: TComponent; const APath: string);
    /// <summary>Schreibt die gemerkten Werte im Formular von ASurface zurück und vergisst sie.</summary>
    procedure Restore(const ASurface: IAtlasDesignSurface);
  end;

implementation

uses
  System.SysUtils;

{ TAtlasPaintValue }

class function TAtlasPaintValue.Resolve(AInstance: TObject; const APath: string; out AObject: TObject;
  out AProp: PPropInfo): Boolean;
var
  mParts: TArray<string>;
  mIndex: Integer;
  mProp: PPropInfo;
begin
  AObject := AInstance;
  AProp := nil;
  mParts := APath.Split(['.']);
  for mIndex := 0 to High(mParts) - 1 do
  begin
    mProp := GetPropInfo(AObject, mParts[mIndex]);
    if (mProp = nil) or (mProp.PropType^.Kind <> tkClass) then
    begin
      Exit(False);
    end;
    AObject := GetObjectProp(AObject, mProp);
    if AObject = nil then
    begin
      Exit(False);
    end;
  end;
  AProp := GetPropInfo(AObject, mParts[High(mParts)]);
  Result := (AProp <> nil) and (AProp.SetProc <> nil);
end;

class function TAtlasPaintValue.Read(AObject: TObject; AProp: PPropInfo): TAtlasPaintValue;
var
  mObject: TObject;
begin
  Result := Default(TAtlasPaintValue);
  Result.Kind := AProp.PropType^.Kind;
  case Result.Kind of
    tkInteger, tkChar, tkWChar, tkEnumeration, tkSet:
      Result.Ordinal := GetOrdProp(AObject, AProp);
    tkInt64:
      Result.Ordinal := GetInt64Prop(AObject, AProp);
    tkFloat:
      Result.Float := GetFloatProp(AObject, AProp);
    tkString, tkLString, tkWString, tkUString:
      Result.Text := GetStrProp(AObject, AProp);
    tkMethod:
      Result.Method := GetMethodProp(AObject, AProp);
    tkClass:
      begin
        mObject := GetObjectProp(AObject, AProp);
        if mObject is TStrings then
        begin
          // Den Inhalt merken: Das Objekt selbst gehört dem Ziel und bleibt.
          Result.Text := TStrings(mObject).Text;
        end
        else if mObject is TComponent then
        begin
          Result.Reference := TComponent(mObject);
        end;
      end;
  else
    // Übrige Arten (Variant, Record, Interface …) malt der Pinsel nicht; nichts zu merken.
    Exit;
  end;
end;

procedure TAtlasPaintValue.Write(AObject: TObject; AProp: PPropInfo);
var
  mTarget: TObject;
begin
  case Kind of
    tkInteger, tkChar, tkWChar, tkEnumeration, tkSet:
      SetOrdProp(AObject, AProp, Ordinal);
    tkInt64:
      SetInt64Prop(AObject, AProp, Ordinal);
    tkFloat:
      SetFloatProp(AObject, AProp, Float);
    tkString, tkLString, tkWString, tkUString:
      SetStrProp(AObject, AProp, Text);
    tkMethod:
      SetMethodProp(AObject, AProp, Method);
    tkClass:
      begin
        mTarget := GetObjectProp(AObject, AProp);
        if mTarget is TStrings then
        begin
          TStrings(mTarget).Text := Text;
        end
        else
        begin
          SetObjectProp(AObject, AProp, Reference);
        end;
      end;
  else
    // Übrige Arten hat ReadValue nicht gemerkt; nichts zurückzuschreiben.
    Exit;
  end;
end;

{ TAtlasPaintUndo }

procedure TAtlasPaintUndo.Notification(AComponent: TComponent; AOperation: TOperation);
var
  mIndex: Integer;
begin
  inherited Notification(AComponent, AOperation);
  if AOperation <> opRemove then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FItems) do
  begin
    if FItems[mIndex].Value.Reference = AComponent then
    begin
      FItems[mIndex].Value.Reference := nil;
    end;
  end;
end;

procedure TAtlasPaintUndo.Clear;
var
  mItem: TAtlasPaintOld;
begin
  for mItem in FItems do
  begin
    if mItem.Value.Reference <> nil then
    begin
      mItem.Value.Reference.RemoveFreeNotification(Self);
    end;
  end;
  FItems := nil;
end;

function TAtlasPaintUndo.Count: Integer;
begin
  Result := Length(FItems);
end;

procedure TAtlasPaintUndo.Keep(const ASurface: IAtlasDesignSurface; ATarget: TComponent; const APath: string);
var
  mObject: TObject;
  mProp: PPropInfo;
  mItem: TAtlasPaintOld;
begin
  if not TAtlasPaintValue.Resolve(ATarget, APath, mObject, mProp) then
  begin
    Exit;
  end;
  mItem := Default(TAtlasPaintOld);
  mItem.Component := ATarget.Name;
  mItem.Path := APath;
  mItem.Value := TAtlasPaintValue.Read(mObject, mProp);
  if mItem.Value.Method.Code <> nil then
  begin
    mItem.Handler := ASurface.MethodName(mItem.Value.Method);
  end;
  if mItem.Value.Reference <> nil then
  begin
    mItem.Referred := True;
    if mItem.Value.Reference.Owner = ASurface.Root then
    begin
      mItem.ReferenceName := mItem.Value.Reference.Name;
    end;
    mItem.Value.Reference.FreeNotification(Self);
  end;
  FItems := FItems + [mItem];
end;

function TAtlasPaintUndo.Renew(const ASurface: IAtlasDesignSurface; AProp: PPropInfo;
  var AItem: TAtlasPaintOld): Boolean;
var
  mMethod: TMethod;
  mFound: TComponent;
begin
  Result := True;
  if AItem.Value.Method.Code <> nil then
  begin
    // Die gemerkte Adresse gilt nur im damaligen Designer; eine fehlende Methode lässt das Ereignis leer.
    Result := AItem.Handler <> '';
    mMethod := Default(TMethod);
    if Result and ASurface.MethodExists(AItem.Handler) then
    begin
      mMethod := ASurface.CreateMethod(AItem.Handler, GetTypeData(AProp.PropType{$IFNDEF FPC}^{$ENDIF}));
    end;
    AItem.Value.Method := mMethod;
  end
  else if AItem.Referred and (AItem.Value.Reference = nil) then
  begin
    // Freigegeben: Im neu geöffneten Formular heißt die Komponente wieder so, sonst ist sie gelöscht.
    Result := AItem.ReferenceName <> '';
    if Result then
    begin
      mFound := ASurface.Root.FindComponent(AItem.ReferenceName);
      if (mFound <> nil) and
        mFound.InheritsFrom(GetTypeData(AProp.PropType{$IFNDEF FPC}^{$ENDIF}).ClassType) then
      begin
        AItem.Value.Reference := mFound;
      end;
    end;
  end;
end;

procedure TAtlasPaintUndo.Restore(const ASurface: IAtlasDesignSurface);
var
  mIndex: Integer;
  mComponent: TComponent;
  mObject: TObject;
  mProp: PPropInfo;
  mItem: TAtlasPaintOld;
begin
  // Rückwärts: Bei mehrfach gesetzten Pfaden gilt am Ende der älteste Wert.
  for mIndex := High(FItems) downto 0 do
  begin
    mItem := FItems[mIndex];
    mComponent := ASurface.Root.FindComponent(mItem.Component);
    if (mComponent <> nil) and TAtlasPaintValue.Resolve(mComponent, mItem.Path, mObject, mProp) and
      Renew(ASurface, mProp, mItem) then
    begin
      mItem.Value.Write(mObject, mProp);
    end;
  end;
  Clear;
end;

end.
