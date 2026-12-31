/// <summary>Ortsstapel ohne VCL und OTA: bewusst gemerkte Stellen einer IDE-Sitzung, unabhängig vom
/// Navigationsverlauf.</summary>
/// <remarks>
/// Ortsstapel (#2563) ohne VCL und Open Tools API: bewusst gemerkte Stellen einer IDE-Sitzung („hierher will ich
/// zurück“), unabhängig vom Navigationsverlauf. Merken legt oben ab (höchstens cMaxPlaces, die älteste fällt weg;
/// dieselbe Zeile wie oben ersetzt nur die Spalte), Zurück nimmt die oberste, ein Eintrag aus der Liste nimmt ihn und
/// alles darüber. Jede Stelle merkt ihre Zeile mit Umfeld (TAtlasLineAnchors) und findet sie beim Sprung im
/// aktuellen Text wieder; ist die Zeile nicht mehr zuzuordnen, bleibt die gemerkte Zeile (auf den Text begrenzt).
/// Der Ablauf mit IDE, Statusfeld und Liste steht in Atlas.IDE.Bookmarks.Marks.Internals.PlaceService. Nicht
/// threadsicher.
/// </remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.PlaceStack;

interface

uses
  Atlas.Text.Anchors.Line;

type
  /// <summary>Gemerkte Stelle: Datei, Zeile und Spalte (0-basiert), Beschriftung (umgebendes Symbol) und Anker.
  /// </summary>
  TAtlasPlace = record
    FileName: string;
    Line: Integer;
    Column: Integer;
    Caption: string;
    Anchor: TAtlasLineAnchor;
  end;

  TAtlasPlaceStack = class
  public const
    /// <summary>Höchstzahl der gemerkten Stellen.</summary>
    cMaxPlaces = 20;
  public
    /// <summary>Stelle an ALine/AColumn von AFileName mit Text AText merken.</summary>
    class function Capture(const AFileName, AText: string; ALine, AColumn: Integer;
      const ACaption: string): TAtlasPlace; static;
    /// <summary>APlace oben auf AStack legen; steht oben dieselbe Zeile derselben Datei, wird sie ersetzt. Über
    /// cMaxPlaces fällt die unterste weg.</summary>
    class procedure Push(var AStack: TArray<TAtlasPlace>; const APlace: TAtlasPlace); static;
    /// <summary>Oberste Stelle nehmen; False bei leerem Stapel.</summary>
    class function Pop(var AStack: TArray<TAtlasPlace>; out APlace: TAtlasPlace): Boolean; static;
    /// <summary>Stelle AIndex (0 = unterste) nehmen und alles darüber vom Stapel; False außerhalb.</summary>
    class function TakeAt(var AStack: TArray<TAtlasPlace>; AIndex: Integer; out APlace: TAtlasPlace): Boolean;
      static;
    /// <summary>Zeile von APlace im aktuellen Text AText; nicht zuzuordnen: die gemerkte, auf den Text begrenzt.
    /// </summary>
    class function Relocate(const APlace: TAtlasPlace; const AText: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.PathKeys;

{ TAtlasPlaceStack }

class function TAtlasPlaceStack.Capture(const AFileName, AText: string; ALine, AColumn: Integer;
  const ACaption: string): TAtlasPlace;
begin
  Result := Default(TAtlasPlace);
  Result.FileName := AFileName;
  Result.Line := Max(ALine, 0);
  Result.Column := Max(AColumn, 0);
  Result.Caption := ACaption;
  Result.Anchor := TAtlasLineAnchors.Capture(TAtlasLineAnchors.Lines(AText), Result.Line);
end;

class procedure TAtlasPlaceStack.Push(var AStack: TArray<TAtlasPlace>; const APlace: TAtlasPlace);
var
  mTop: Integer;
begin
  mTop := High(AStack);
  if (mTop >= 0) and TPathKeys.Same(AStack[mTop].FileName, APlace.FileName) and (AStack[mTop].Line = APlace.Line) then
  begin
    AStack[mTop] := APlace;
    Exit;
  end;
  if Length(AStack) >= cMaxPlaces then
  begin
    Delete(AStack, 0, Length(AStack) - cMaxPlaces + 1);
  end;
  SetLength(AStack, Length(AStack) + 1);
  AStack[High(AStack)] := APlace;
end;

class function TAtlasPlaceStack.Pop(var AStack: TArray<TAtlasPlace>; out APlace: TAtlasPlace): Boolean;
begin
  Result := TakeAt(AStack, High(AStack), APlace);
end;

class function TAtlasPlaceStack.TakeAt(var AStack: TArray<TAtlasPlace>; AIndex: Integer;
  out APlace: TAtlasPlace): Boolean;
begin
  APlace := Default(TAtlasPlace);
  Result := (AIndex >= 0) and (AIndex <= High(AStack));
  if not Result then
  begin
    Exit;
  end;
  APlace := AStack[AIndex];
  SetLength(AStack, AIndex);
end;

class function TAtlasPlaceStack.Relocate(const APlace: TAtlasPlace; const AText: string): Integer;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasLineAnchors.Lines(AText);
  if TAtlasLineAnchors.Locate(mLines, APlace.Anchor, Result) = TAtlasLineMatch.Orphaned then
  begin
    Result := APlace.Line;
  end;
  Result := EnsureRange(Result, 0, Max(High(mLines), 0));
end;

end.
