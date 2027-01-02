/// <summary>Laufende Funktion von Atlas im Hauptthread, lesbar aus jedem Thread.</summary>
/// <remarks>
/// Laufende Funktion im Hauptthread (#1988, #4009): TAtlasGuard.Run legt sein Feature auf einen kleinen Stapel fester
/// Größe (ohne Sperre und ohne Speicher), RunIde einen Eintrag „IDE“, ein modaler Dialog einen Eintrag „Dialog“. Der
/// Einfrier-Wächter liest den obersten Eintrag, während der Hauptthread steht:
/// - Named nennt die Funktion für das Protokoll. Ein Hänger im modalen Dialog nennt die Funktion, die ihn öffnete.
/// - Current nennt die Funktion, die für einen Hänger einsteht (Hänger-Sicherung): Arbeit der IDE und die Zeit im
///   modalen Dialog gehören keiner. Läuft im Dialog ein eigener Aufruf über TAtlasGuard.Run, gilt wieder dieser.
/// - InCommand sagt, ob sie in einem ausdrücklichen Befehl des Benutzers läuft (TAtlasCommandScope): Der legt einen
///   Eintrag „Befehl“ unter seine Funktion. Was in einem modalen Dialog des Befehls läuft, gehört nicht dazu.
/// Nur der Hauptthread schreibt; in anderen Threads tun Enter und Leave nichts.</remarks>
unit Atlas.Plugin.Diagnostics.RunningFeature;

interface

uses
  Atlas.Plugin.Diagnostics.Contract;

type
  /// <summary>Stapel der laufenden Funktionen, innerste oben.</summary>
  TAtlasRunningFeature = class
  private const
    cMax = 32;
    // Arbeit der IDE innerhalb eines Aufrufs von Atlas.
    cIde = -1;
    // Modaler Dialog: Der Hauptthread wartet auf den Benutzer.
    cModal = -2;
    // Befehl des Benutzers; die Einträge darüber laufen in ihm.
    cCommand = -3;
    // Kein Eintrag.
    cNone = -4;
  private class var
    FEntries: array[0..cMax - 1] of Integer;
    FDepth: Integer;
    /// <summary>AEntry auflegen; Ergebnis für Leave, -1 in anderen Threads.</summary>
    class function Push(AEntry: Integer): Integer; static;
    /// <summary>Nimmt den obersten Eintrag AEntry samt allem darüber vom Stapel; ohne ihn geschieht nichts.</summary>
    class procedure Pop(AEntry: Integer); static;
    /// <summary>Oberster Eintrag, der nicht in ASkip steht; cNone ohne.</summary>
    class function Top(const ASkip: array of Integer): Integer; static;
    /// <summary>Zahl der lesbaren Einträge; tiefere Aufrufe als cMax stehen nicht im Stapel.</summary>
    class function Count: Integer; static;
    /// <summary>AEntry als Funktion; False für die IDE, den Dialog, den Befehl und cNone.</summary>
    class function ToFeature(AEntry: Integer; out AFeature: TAtlasFeature): Boolean; static;
  public
    /// <summary>Im Hauptthread beginnt AFeature; das Ergebnis geht an Leave.</summary>
    class function Enter(AFeature: TAtlasFeature): Integer; static;
    /// <summary>Im Hauptthread beginnt Arbeit der IDE; das Ergebnis geht an Leave.</summary>
    class function EnterIde: Integer; static;
    /// <summary>Ende des Aufrufs, dessen Enter bzw. EnterIde AToken lieferte.</summary>
    class procedure Leave(AToken: Integer); static;
    /// <summary>Ein modaler Dialog geht auf (Hauptthread).</summary>
    class procedure ModalBegin; static;
    /// <summary>Der zuletzt gemeldete modale Dialog ist zu; ohne ihn geschieht nichts.</summary>
    class procedure ModalEnd; static;
    /// <summary>Ein Befehl des Benutzers beginnt (Hauptthread).</summary>
    class procedure CommandBegin; static;
    /// <summary>Der zuletzt begonnene Befehl ist zu Ende; ohne ihn geschieht nichts.</summary>
    class procedure CommandEnd; static;
    /// <summary>Läuft, was gerade den Hauptthread belegt, in einem Befehl des Benutzers? Nicht im modalen Dialog, den
    /// er geöffnet hat. Aus jedem Thread.</summary>
    class function InCommand: Boolean; static;
    /// <summary>Funktion, die gerade den Hauptthread belegt; False ohne, während Arbeit der IDE und im modalen Dialog.
    /// Aus jedem Thread.</summary>
    class function Current(out AFeature: TAtlasFeature): Boolean; static;
    /// <summary>Wie Current, im modalen Dialog aber die Funktion darunter; für das Protokoll.</summary>
    class function Named(out AFeature: TAtlasFeature): Boolean; static;
  end;

implementation

uses
  System.Classes,
  System.Math;

/// <summary>Steht AValue in AValues?</summary>
function MatchInt(AValue: Integer; const AValues: array of Integer): Boolean;
var
  mValue: Integer;
begin
  Result := False;
  for mValue in AValues do
  begin
    Result := Result or (mValue = AValue);
  end;
end;

{ TAtlasRunningFeature }

class function TAtlasRunningFeature.Push(AEntry: Integer): Integer;
begin
  Result := -1;
  if TThread.CurrentThread.ThreadID <> MainThreadID then
  begin
    Exit;
  end;
  Result := FDepth;
  // Erst der Eintrag, dann die Tiefe: Der Wächter liest nie einen alten Eintrag unter der neuen Tiefe.
  if Result < cMax then
  begin
    FEntries[Result] := AEntry;
  end;
  FDepth := Result + 1;
end;

class function TAtlasRunningFeature.Count: Integer;
begin
  Result := Min(FDepth, cMax);
end;

class function TAtlasRunningFeature.ToFeature(AEntry: Integer; out AFeature: TAtlasFeature): Boolean;
begin
  AFeature := Low(TAtlasFeature);
  Result := (AEntry >= Ord(Low(TAtlasFeature))) and (AEntry <= Ord(High(TAtlasFeature)));
  if Result then
  begin
    AFeature := TAtlasFeature(AEntry);
  end;
end;

class function TAtlasRunningFeature.Enter(AFeature: TAtlasFeature): Integer;
begin
  Result := Push(Ord(AFeature));
end;

class function TAtlasRunningFeature.EnterIde: Integer;
begin
  Result := Push(cIde);
end;

class procedure TAtlasRunningFeature.Leave(AToken: Integer);
begin
  if AToken >= 0 then
  begin
    FDepth := AToken;
  end;
end;

class procedure TAtlasRunningFeature.ModalBegin;
begin
  Push(cModal);
end;

class procedure TAtlasRunningFeature.ModalEnd;
begin
  Pop(cModal);
end;

class procedure TAtlasRunningFeature.CommandBegin;
begin
  Push(cCommand);
end;

class procedure TAtlasRunningFeature.CommandEnd;
begin
  Pop(cCommand);
end;

class function TAtlasRunningFeature.InCommand: Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := Count - 1 downto 0 do
  begin
    case FEntries[mIndex] of
      cCommand:
        Exit(True);
      cModal:
        Exit(False);
    end;
  end;
end;

class procedure TAtlasRunningFeature.Pop(AEntry: Integer);
var
  mIndex: Integer;
begin
  if TThread.CurrentThread.ThreadID <> MainThreadID then
  begin
    Exit;
  end;
  for mIndex := Count - 1 downto 0 do
  begin
    if FEntries[mIndex] = AEntry then
    begin
      FDepth := mIndex;
      Exit;
    end;
  end;
end;

class function TAtlasRunningFeature.Top(const ASkip: array of Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := Count - 1 downto 0 do
  begin
    Result := FEntries[mIndex];
    if not MatchInt(Result, ASkip) then
    begin
      Exit;
    end;
  end;
  Result := cNone;
end;

class function TAtlasRunningFeature.Current(out AFeature: TAtlasFeature): Boolean;
begin
  Result := ToFeature(Top([cCommand]), AFeature);
end;

class function TAtlasRunningFeature.Named(out AFeature: TAtlasFeature): Boolean;
begin
  Result := ToFeature(Top([cCommand, cModal]), AFeature);
end;

end.
