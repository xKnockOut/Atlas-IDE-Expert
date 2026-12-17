/// <summary>Zugriff auf das Steuerelement der Reiter im Editorfenster, geprüft über die
/// Laufzeit-Typinformation.</summary>
/// <remarks>
/// Zugriff auf das Steuerelement der Reiter im Editorfenster (#563). Die Open Tools API kennt es nicht; die IDE führt
/// es als „TabControl“ (TTabSet-Abkömmling) mit der veröffentlichten Eigenschaft „Tabs“ (siehe
/// Atlas.ToolsApi.Editor.Tabs). Wo ein Reiter liegt, sagt seine Methode ItemRect(Index). Weil weder diese Methode noch
/// die Klasse zugesichert sind, prüft Probe sie über die Laufzeit-Typinformation, bevor Atlas etwas zeichnet: Fehlt
/// etwas, nennt Probe den Grund und Atlas zeichnet nichts (die Marken schalten sich selbst ab, die Reiter bleiben
/// unberührt). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.TabMarkers.Hosting.Strip;

interface

uses
  System.Classes,
  System.Rtti,
  System.Types,
  Vcl.Controls;

type
  TAtlasTabStrip = class
  private
    FControl: TWinControl;
    FContext: TRttiContext;
    FItemRect: TRttiMethod;
    FFailures: Integer;
    FLastError: string;
    /// <summary>Merkt das Steuerelement AControl und seine Methode ItemRect AItemRect.</summary>
    constructor Create(AControl: TWinControl; AItemRect: TRttiMethod);
  public
    /// <summary>Den Zugriff auf AControl aufbauen; nil mit dem Grund in AReason, wenn AControl kein Fenster ist, keine
    /// Reiter führt oder ItemRect nicht kennt.</summary>
    class function Probe(AControl: TComponent; out AReason: string): TAtlasTabStrip; static;
    destructor Destroy; override;
    /// <summary>Beschriftungen der Reiter in ihrer Reihenfolge.</summary>
    function Captions: TArray<string>;
    /// <summary>Rechteck des Reiters in Koordinaten des Steuerelements; leer, wenn der Reiter nicht sichtbar ist oder
    /// ItemRect scheitert.</summary>
    function RectOf(AIndex: Integer): TRect;
    /// <summary>Der Reiter unter APoint (Koordinaten des Steuerelements); -1 ohne.</summary>
    function IndexAt(const APoint: TPoint): Integer;
    /// <summary>Wie oft ItemRect hintereinander scheiterte; wer zeichnet, hört ab mehreren Fehlschlägen auf.</summary>
    property Failures: Integer read FFailures;
    /// <summary>Meldung des letzten Fehlschlags von ItemRect; leer, wenn es nie scheiterte.</summary>
    property LastError: string read FLastError;
    /// <summary>Das Steuerelement der Reiter.</summary>
    property Control: TWinControl read FControl;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo;

const
  cTabsProperty = 'Tabs';
  cItemRect = 'ItemRect';
  // Gründe, warum ein Steuerelement keine Reiter sind (Protokoll).
  cNotWindowControl = 'not a window control';
  cNoTabsProperty = 'no published Tabs property';
  cNoItemRect = 'no ItemRect(Integer): TRect';

/// <summary>Reiter-Beschriftungen als TStrings aus der veröffentlichten Eigenschaft „Tabs“; nil ohne.</summary>
function TabStrings(AComponent: TComponent): TStrings;
var
  mValue: TObject;
begin
  Result := nil;
  if (AComponent = nil) or not IsPublishedProp(AComponent, cTabsProperty) or
    (PropType(AComponent, cTabsProperty) <> tkClass) then
  begin
    Exit;
  end;
  mValue := GetObjectProp(AComponent, cTabsProperty);
  if mValue is TStrings then
  begin
    Result := TStrings(mValue);
  end;
end;

/// <summary>Die Methode ItemRect(Index: Integer): TRect der Klasse; nil, wenn sie anders aussieht oder fehlt.</summary>
function FindItemRect(const AContext: TRttiContext; AClass: TClass): TRttiMethod;
var
  mParams: TArray<TRttiParameter>;
  mType: TRttiType;
begin
  Result := nil;
  mType := AContext.GetType(AClass);
  if mType <> nil then
  begin
    Result := mType.GetMethod(cItemRect);
  end;
  if Result = nil then
  begin
    Exit;
  end;
  mParams := Result.GetParameters;
  if (Length(mParams) <> 1) or (mParams[0].ParamType = nil) or (mParams[0].ParamType.Handle <> TypeInfo(Integer)) or
    (Result.ReturnType = nil) or (Result.ReturnType.Handle <> TypeInfo(TRect)) then
  begin
    Result := nil;
  end;
end;

{ TAtlasTabStrip }

constructor TAtlasTabStrip.Create(AControl: TWinControl; AItemRect: TRttiMethod);
begin
  inherited Create;
  FControl := AControl;
  FItemRect := AItemRect;
end;

class function TAtlasTabStrip.Probe(AControl: TComponent; out AReason: string): TAtlasTabStrip;
var
  mContext: TRttiContext;
  mMethod: TRttiMethod;
begin
  Result := nil;
  AReason := '';
  if not (AControl is TWinControl) then
  begin
    AReason := cNotWindowControl;
    Exit;
  end;
  if TabStrings(AControl) = nil then
  begin
    AReason := cNoTabsProperty;
    Exit;
  end;
  mContext := TRttiContext.Create;
  mMethod := FindItemRect(mContext, AControl.ClassType);
  if mMethod = nil then
  begin
    AReason := cNoItemRect;
    Exit;
  end;
  Result := TAtlasTabStrip.Create(TWinControl(AControl), mMethod);
  Result.FContext := mContext;
end;

destructor TAtlasTabStrip.Destroy;
begin
  FItemRect := nil;
  FContext.Free;
  inherited Destroy;
end;

function TAtlasTabStrip.Captions: TArray<string>;
var
  mTabs: TStrings;
begin
  Result := nil;
  mTabs := TabStrings(FControl);
  if mTabs <> nil then
  begin
    Result := mTabs.ToStringArray;
  end;
end;

function TAtlasTabStrip.RectOf(AIndex: Integer): TRect;
var
  mValue: TValue;
begin
  Result := TRect.Empty;
  try
    mValue := FItemRect.Invoke(FControl, [TValue.From<Integer>(AIndex)]);
    Result := mValue.AsType<TRect>;
    FFailures := 0;
  except
    on E: Exception do
    begin
      // Der Aufrufer entscheidet, wann er aufgibt (Failures) und meldet den Grund (LastError).
      Inc(FFailures);
      FLastError := E.ClassName + ': ' + E.Message;
    end;
  end;
end;

function TAtlasTabStrip.IndexAt(const APoint: TPoint): Integer;
var
  mCount, mIndex: Integer;
  mRect: TRect;
begin
  Result := -1;
  mCount := Length(Captions);
  for mIndex := 0 to mCount - 1 do
  begin
    mRect := RectOf(mIndex);
    if not mRect.IsEmpty and mRect.Contains(APoint) then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
end;

end.
