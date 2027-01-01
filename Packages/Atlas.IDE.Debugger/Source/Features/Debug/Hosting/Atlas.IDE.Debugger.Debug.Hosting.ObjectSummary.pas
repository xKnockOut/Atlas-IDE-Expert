/// <summary>Zusammenfassung von Objekten beim Debuggen (#3110) für die Werte im Editor und das Fenster
/// „Auswerten“.</summary>
/// <remarks>
///   - Summary: statt des ersten Felds, das der Debugger zeigt („(FComponentStyle:[csInheritable])“), der
///     Ersatztext der Visualisierer (Datenmenge mit Zustand und Datensatz, sonst Klassenname und Name). Die
///     Auswertungen dafür laufen als eigene Auswertungen ohne Fortsetzen (BeginInternal/EndInternal).
///   - Cached: dasselbe, je Halt zwischengespeichert; das Fenster „Auswerten“ fragt bei jedem Abgleich der Zeilen.
///   - Release gibt den Zwischenspeicher frei (Abmelden des Teils).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ObjectSummary;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.Visualizers;

type
  TAtlasIdeDebugObjectSummary = class
  private
    FDebug: TAtlasDebugContext;
    FVisualizers: TAtlasIdeVisualizers;
    FCache: TDictionary<string, string>;
    FStop: Integer;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AVisualizers: TAtlasIdeVisualizers);
    /// <summary>Zusammenfassung des Werts AText von AExpression; ATypeName ist der deklarierte Typ ('' unbekannt),
    /// ACalls erlaubt Aufrufe (ClassName ohne Typ). '' = den Text des Debuggers lassen.</summary>
    function Summary(const AExpression, ATypeName, AText: string; ACalls: Boolean): string;
    /// <summary>Wie Summary ohne Typ, je Halt zwischengespeichert.</summary>
    function Cached(const AExpression, AText: string; ACalls: Boolean): string;
    /// <summary>Zwischenspeicher freigeben.</summary>
    procedure Release;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.Session;

{ TAtlasIdeDebugObjectSummary }

constructor TAtlasIdeDebugObjectSummary.Create(ADebug: TAtlasDebugContext; AVisualizers: TAtlasIdeVisualizers);
begin
  inherited Create;
  FDebug := ADebug;
  FVisualizers := AVisualizers;
end;

function TAtlasIdeDebugObjectSummary.Summary(const AExpression, ATypeName, AText: string;
  ACalls: Boolean): string;
var
  mChain: TArray<string>;
begin
  Result := '';
  if (AExpression = '') or not FDebug.ValueLogic.Evaluate.IsStructured(AText) or
    (TAtlasIdeDebugSession.StoppedThread = nil) then
  begin
    Exit;
  end;
  mChain := nil;
  if ATypeName <> '' then
  begin
    mChain := [ATypeName];
  end;
  FDebug.Session.BeginInternal;
  try
    Result := FVisualizers.HoverText(AExpression, mChain, AText, ACalls);
  finally
    FDebug.Session.EndInternal;
  end;
end;

function TAtlasIdeDebugObjectSummary.Cached(const AExpression, AText: string; ACalls: Boolean): string;
var
  mKey: string;
begin
  if FCache = nil then
  begin
    FCache := TDictionary<string, string>.Create;
  end;
  // Neuer Halt: Werte können sich geändert haben.
  if FStop <> FDebug.Session.StopCount then
  begin
    FCache.Clear;
    FStop := FDebug.Session.StopCount;
  end;
  mKey := AExpression + #0 + AText + #0 + BoolToStr(ACalls, True);
  if not FCache.TryGetValue(mKey, Result) then
  begin
    Result := Summary(AExpression, '', AText, ACalls);
    FCache.Add(mKey, Result);
  end;
end;

procedure TAtlasIdeDebugObjectSummary.Release;
begin
  FreeAndNil(FCache);
  FStop := 0;
end;

end.
