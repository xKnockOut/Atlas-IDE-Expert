/// <summary>Zusammenfassung von Objekten beim Debuggen (#3110) für die Werte im Editor und das Fenster
/// „Auswerten“.</summary>
/// <remarks>
/// Zusammenfassung von Objekten beim Debuggen (#3110) für die Werte im Editor und das Fenster „Auswerten“:
///   - Summary: statt des ersten Felds, das der Debugger zeigt („(FComponentStyle:[csInheritable])“), der
///     Ersatztext der Visualisierer (Datenmenge mit Zustand und Datensatz, sonst Klassenname und Name). Die
///     Auswertungen dafür laufen als eigene Auswertungen ohne Fortsetzen (BeginInternal/EndInternal).
///   - Cached: dasselbe, je Halt zwischengespeichert; das Fenster „Auswerten“ fragt bei jedem Abgleich der Zeilen.
///   - Release gibt den Zwischenspeicher frei (Abmelden des Teils).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ObjectSummary;

interface

uses
  System.Generics.Collections;

type
  TAtlasIdeDebugObjectSummary = class abstract
  private class var
    FCache: TDictionary<string, string>;
    FStop: Integer;
  public
    /// <summary>Zusammenfassung des Werts AText von AExpression; ATypeName ist der deklarierte Typ ('' unbekannt),
    /// ACalls erlaubt Aufrufe (ClassName ohne Typ). '' = den Text des Debuggers lassen.</summary>
    class function Summary(const AExpression, ATypeName, AText: string; ACalls: Boolean): string; static;
    /// <summary>Wie Summary ohne Typ, je Halt zwischengespeichert.</summary>
    class function Cached(const AExpression, AText: string; ACalls: Boolean): string; static;
    /// <summary>Zwischenspeicher freigeben.</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Visualizers;

{ TAtlasIdeDebugObjectSummary }

class function TAtlasIdeDebugObjectSummary.Summary(const AExpression, ATypeName, AText: string;
  ACalls: Boolean): string;
var
  mChain: TArray<string>;
begin
  Result := '';
  if (AExpression = '') or not TAtlasDebugEvaluateSlot.Get.IsStructured(AText) or
    (TAtlasIdeDebugSession.StoppedThread = nil) then
  begin
    Exit;
  end;
  mChain := nil;
  if ATypeName <> '' then
  begin
    mChain := [ATypeName];
  end;
  TAtlasIdeDebugSession.BeginInternal;
  try
    Result := TAtlasIdeVisualizers.HoverText(AExpression, mChain, AText, ACalls);
  finally
    TAtlasIdeDebugSession.EndInternal;
  end;
end;

class function TAtlasIdeDebugObjectSummary.Cached(const AExpression, AText: string; ACalls: Boolean): string;
var
  mKey: string;
begin
  if FCache = nil then
  begin
    FCache := TDictionary<string, string>.Create;
  end;
  // Neuer Halt: Werte können sich geändert haben.
  if FStop <> TAtlasIdeDebugSession.StopCount then
  begin
    FCache.Clear;
    FStop := TAtlasIdeDebugSession.StopCount;
  end;
  mKey := AExpression + #0 + AText + #0 + BoolToStr(ACalls, True);
  if not FCache.TryGetValue(mKey, Result) then
  begin
    Result := Summary(AExpression, '', AText, ACalls);
    FCache.Add(mKey, Result);
  end;
end;

class procedure TAtlasIdeDebugObjectSummary.Release;
begin
  FreeAndNil(FCache);
  FStop := 0;
end;

end.
