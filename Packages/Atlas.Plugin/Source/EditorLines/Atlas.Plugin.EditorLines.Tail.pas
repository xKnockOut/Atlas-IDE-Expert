/// <summary>Platz hinter dem Zeilenende für Inlay-Hints, Blockende-Beschriftungen und Fehlertexte, ohne VCL und
/// OTA.</summary>
/// <remarks>
/// Platz hinter dem Zeilenende (#509), ohne VCL und Open Tools API: Inlay-Hints,
/// Blockende-Beschriftungen (#401, #620) und Fehlertexte (#509) zeichnen alle
/// hinter das letzte Zeichen einer Zeile. Die IDE ruft die Zeichner einer Zeile
/// direkt nacheinander auf, in unbekannter Reihenfolge. Jeder Zeichner fragt
/// mit Start nach seinem linken Rand und meldet mit Finish, wie weit er
/// gezeichnet hat; der nächste beginnt dahinter. Kommt ein Zeichner für
/// dieselbe Zeile ein zweites Mal (neues Zeichnen), beginnt die Zeile neu.
/// Der Stand gilt bewusst prozessweit für alle Zeichner; nur im Hauptthread.
/// </remarks>
unit Atlas.Plugin.EditorLines.Tail;

interface

uses
  System.SysUtils;

type
  TAtlasLineTail = class
  public const
    /// <summary>Abstand zwischen zwei Elementen in Pixeln.</summary>
    cGap = 8;
  private
    class var FKey: string;
    class var FRight: Integer;
    class var FOwners: TArray<Pointer>;
    /// <summary>Hat AOwner in der aktuellen Zeile schon gezeichnet?</summary>
    class function Has(AOwner: Pointer): Boolean; static;
  public
    /// <summary>Schlüssel einer gezeichneten Zeile aus Datei, Zeilen und oberem Rand.</summary>
    class function KeyOf(const AFileName: string; ALogicalLine, AEditorLine, ATop: Integer): string; static;
    /// <summary>Linker Rand für AOwner in der Zeile AKey; mindestens ABase.</summary>
    class function Start(AOwner: Pointer; const AKey: string; ABase: Integer): Integer; static;
    /// <summary>AOwner hat bis ARight gezeichnet.</summary>
    class procedure Finish(AOwner: Pointer; const AKey: string; ARight: Integer); static;
    /// <summary>Vergisst alles (Tests, Entladen).</summary>
    class procedure Reset; static;
  end;

implementation

{ TAtlasLineTail }

class function TAtlasLineTail.Has(AOwner: Pointer): Boolean;
var
  mOwner: Pointer;
begin
  for mOwner in FOwners do
  begin
    if mOwner = AOwner then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasLineTail.KeyOf(const AFileName: string; ALogicalLine, AEditorLine, ATop: Integer): string;
begin
  Result := AFileName + '|' + IntToStr(ALogicalLine) + '|' + IntToStr(AEditorLine) + '|' + IntToStr(ATop);
end;

class function TAtlasLineTail.Start(AOwner: Pointer; const AKey: string; ABase: Integer): Integer;
begin
  // Andere Zeile oder derselbe Zeichner noch einmal: die Zeile wird neu gezeichnet.
  if (AKey <> FKey) or Has(AOwner) then
  begin
    FKey := AKey;
    FRight := ABase;
    FOwners := nil;
  end;
  if FRight > ABase then
  begin
    Result := FRight;
  end
  else
  begin
    Result := ABase;
  end;
end;

class procedure TAtlasLineTail.Finish(AOwner: Pointer; const AKey: string; ARight: Integer);
begin
  if AKey <> FKey then
  begin
    Exit;
  end;
  if ARight + cGap > FRight then
  begin
    FRight := ARight + cGap;
  end;
  if not Has(AOwner) then
  begin
    FOwners := FOwners + [AOwner];
  end;
end;

class procedure TAtlasLineTail.Reset;
begin
  FKey := '';
  FRight := 0;
  FOwners := nil;
end;

end.
