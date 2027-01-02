/// <summary>Werte der Schnellleiste: Eigenschaften über RTTI lesen und setzen, gemerkt bis zur nächsten
/// Änderung.</summary>
/// <remarks>
/// Für Atlas.IDE.Designer.Forms.Hosting.SelectionBar:
/// - Read und Write lesen und setzen eine Eigenschaft über RTTI, auch über
///   einen Pfad (Font.Size); Read prüft auf Wunsch den Typ (TAlignment).
/// - Die Knöpfe mit den Werten der Auswahl bleiben bis zur nächsten Meldung des
///   Designers gemerkt (Changed, Forget, #3431, #3504): Alle Werte
///   neu zu lesen kostet mit Strg+A über 1 500 Steuerelementen bis 313 ms.
///   Fill liest jede Eigenschaft nur einmal, auch
///   wenn mehrere Knöpfe sie zeigen, und meldet sich beim Einfrier-Wächter an.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.SelectionBarValues;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Vcl.Controls,
  Atlas.IDE.Designer.Forms.Contract.SelectionBar,
  Atlas.IDE.Designer.Forms.Hosting.SelectionBarView,
  Atlas.IDE.Designer.Forms.Hosting.OpenWatch;

type
  TAtlasSelectionBarValues = class
  private
    FChanges: TAtlasDesignerChanges;
    FFound: Boolean;
    FButtons: TArray<TAtlasBarButton>;
    FProps: TDictionary<string, TArray<TAtlasBarProp>>;
  public
    /// <summary>Legt die Ablage an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Wert als Text; False ohne die Eigenschaft oder mit anderem Typ (AType leer = jeder).</summary>
    class function Read(AObject: TObject; const APath, AType: string; out AValue: string): Boolean; static;
    /// <summary>Wert setzen, wenn AObject die Eigenschaft hat.</summary>
    class procedure Write(AObject: TObject; const APath, AValue: string); static;
    /// <summary>Für den Schlüssel AKey (Formular, Knöpfe) seit dem letzten Mal: Meldung des Designers, andere
    /// Auswahl oder anderer Schlüssel.</summary>
    function Changed(const AKey: string): Boolean;
    /// <summary>Der nächste Aufruf von Changed ist fällig.</summary>
    procedure Reset;
    /// <summary>Knöpfe vergessen: Fill liest sie beim nächsten Mal neu.</summary>
    procedure Forget;
    /// <summary>Werte der Eigenschaft für jedes Steuerelement aus AControls; während Fill je Eigenschaft einmal. Was
    /// sich nicht lesen lässt, fehlt.</summary>
    function Props(const AControls: TArray<TControl>; const APath, AType: string): TArray<TAtlasBarProp>;
    /// <summary>Ohne gemerkte Knöpfe für ACount Einträge: Knopf je Index über AButtonOf.</summary>
    procedure Fill(ACount: Integer; const AButtonOf: TFunc<Integer, TAtlasBarButton>);
    /// <summary>Gemerkten Knopf AIndex ersetzen (Format-Pinsel je Takt).</summary>
    procedure SetButton(AIndex: Integer; const AButton: TAtlasBarButton);
    /// <summary>Gemerkte Knöpfe.</summary>
    property Buttons: TArray<TAtlasBarButton> read FButtons;
    /// <summary>Ergebnis des letzten Lesens der Auswahl (mindestens zwei Steuerelemente).</summary>
    property Found: Boolean read FFound write FFound;
  end;

implementation

uses
  System.TypInfo,
  System.Variants,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Hangs;

const
  cActivity = 'Schnellleiste: Werte';

function ResolveProp(AObject: TObject; const APath: string; out ATarget: TObject; out AInfo: PPropInfo): Boolean;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  ATarget := AObject;
  AInfo := nil;
  mParts := APath.Split(['.']);
  for mIndex := 0 to High(mParts) do
  begin
    if ATarget = nil then
    begin
      Exit(False);
    end;
    AInfo := GetPropInfo(ATarget, mParts[mIndex]);
    if AInfo = nil then
    begin
      Exit(False);
    end;
    if mIndex < High(mParts) then
    begin
      if AInfo^.PropType^^.Kind <> tkClass then
      begin
        Exit(False);
      end;
      ATarget := GetObjectProp(ATarget, AInfo);
    end;
  end;
  Result := (ATarget <> nil) and (AInfo <> nil);
end;

/// <summary>Wert von APath an AObject; ohne die Eigenschaft oder mit einer Ausnahme beim Lesen Missing. Die Leiste
/// zeigt so ihre übrigen Knöpfe, statt je Takt am selben Wert zu scheitern.</summary>
function PropOf(AObject: TObject; const APath, AType: string): TAtlasBarProp;
var
  mValue: string;
begin
  Result := TAtlasBarProp.Missing;
  try
    if TAtlasSelectionBarValues.Read(AObject, APath, AType, mValue) then
    begin
      Result := TAtlasBarProp.Create(mValue);
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log(Format('Schnellleiste: Lesefehler bei %s.%s (%s)', [AObject.ClassName, APath, E.ClassName]));
    end;
  end;
end;

{ TAtlasSelectionBarValues }

constructor TAtlasSelectionBarValues.Create;
begin
  inherited Create;
  FChanges := TAtlasDesignerChanges.Create;
end;

destructor TAtlasSelectionBarValues.Destroy;
begin
  FProps.Free;
  FChanges.Free;
  inherited Destroy;
end;

class function TAtlasSelectionBarValues.Read(AObject: TObject; const APath, AType: string; out AValue: string): Boolean;
var
  mTarget: TObject;
  mInfo: PPropInfo;
begin
  AValue := '';
  Result := ResolveProp(AObject, APath, mTarget, mInfo) and
    ((AType = '') or SameText(string(mInfo^.PropType^^.Name), AType));
  if Result then
  begin
    AValue := VarToStr(GetPropValue(mTarget, mInfo, True));
  end;
end;

class procedure TAtlasSelectionBarValues.Write(AObject: TObject; const APath, AValue: string);
var
  mTarget: TObject;
  mInfo: PPropInfo;
begin
  if ResolveProp(AObject, APath, mTarget, mInfo) then
  begin
    SetPropValue(mTarget, mInfo, AValue);
  end;
end;

function TAtlasSelectionBarValues.Changed(const AKey: string): Boolean;
begin
  Result := FChanges.Changed(AKey);
end;

procedure TAtlasSelectionBarValues.Reset;
begin
  FChanges.Reset;
end;

procedure TAtlasSelectionBarValues.Forget;
begin
  FButtons := nil;
end;

function TAtlasSelectionBarValues.Props(const AControls: TArray<TControl>; const APath,
  AType: string): TArray<TAtlasBarProp>;
var
  mIndex: Integer;
  mKey: string;
begin
  mKey := APath + #1 + AType;
  if (FProps <> nil) and FProps.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  SetLength(Result, Length(AControls));
  for mIndex := 0 to High(AControls) do
  begin
    Result[mIndex] := PropOf(AControls[mIndex], APath, AType);
  end;
  if FProps <> nil then
  begin
    FProps.AddOrSetValue(mKey, Result);
  end;
end;

procedure TAtlasSelectionBarValues.Fill(ACount: Integer; const AButtonOf: TFunc<Integer, TAtlasBarButton>);
var
  mActivity: IInterface;
  mButtons: TArray<TAtlasBarButton>;
  mIndex: Integer;
begin
  if Length(FButtons) = ACount then
  begin
    Exit;
  end;
  mActivity := TAtlasActivity.Scope(cActivity);
  FreeAndNil(FProps);
  FProps := TDictionary<string, TArray<TAtlasBarProp>>.Create;
  try
    // Scheitert AButtonOf, bleibt FButtons leer, und der nächste Aufruf liest neu.
    FButtons := nil;
    SetLength(mButtons, ACount);
    for mIndex := 0 to ACount - 1 do
    begin
      mButtons[mIndex] := AButtonOf(mIndex);
    end;
    FButtons := mButtons;
  finally
    FreeAndNil(FProps);
  end;
end;

procedure TAtlasSelectionBarValues.SetButton(AIndex: Integer; const AButton: TAtlasBarButton);
begin
  FButtons[AIndex] := AButton;
end;

end.
