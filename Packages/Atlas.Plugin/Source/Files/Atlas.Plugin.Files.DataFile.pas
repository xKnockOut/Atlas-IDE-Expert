/// <summary>Datendateien des Plugins (Favoriten, Verläufe, Lesezeichen, Notizen …) sicher lesen und
/// schreiben.</summary>
/// <remarks>
/// Datendateien des Plugins: Favoriten, Verläufe, Lernstände, Projektübersicht, Lesezeichen,
/// Notizen und die übrigen JSON-Ablagen.
///
/// Ursache kaputter Dateien war das Schreiben: TFile.WriteAllText kürzt die Datei und schreibt sie neu, die
/// Ablagen mit Nachbardatei löschten erst die alte und benannten dann um. Ein Absturz oder eine zweite IDE
/// dazwischen hinterließ eine leere, halbe oder gar keine Datei, und ein Leser konnte einen halben Stand sehen.
/// Write ersetzt jetzt atomar (TAtlasTextFile.Replace: erst daneben schreiben, dann in einem Schritt ersetzen),
/// Load liest, ohne das Ersetzen zu blockieren (TAtlasTextFile.ReadAllBytes).
///
/// Ist der Inhalt trotzdem unbrauchbar (von Hand bearbeitet, von einer älteren Fassung halb geschrieben, kein
/// gültiges UTF-8), legt Load die Datei als "&lt;Name&gt;.defekt" daneben und schreibt eine Zeile ins
/// Plugin-Protokoll, nur mit der Art der Ablage, ohne Pfad. Die Ablage beginnt neu, die alten Daten bleiben zum
/// Nachsehen erhalten, statt beim nächsten Speichern still überschrieben zu werden.
///
/// Lässt sich eine vorhandene Datei nicht lesen (gesperrt, Lesefehler), meldet Load Kept: Die Ablage arbeitet
/// ohne ihren Inhalt und darf die Datei nicht überschreiben, sonst gingen deren Daten verloren. Das steht einmal
/// je Art und Sitzung im Protokoll.
///
/// Geschrieben wird UTF-8 ohne BOM, wie bei JSON üblich; gelesen wird mit und ohne BOM.
/// </remarks>
unit Atlas.Plugin.Files.DataFile;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Text.TestSeam;

type
  /// <summary>Ergebnis von TAtlasDataFile.Load.</summary>
  TAtlasDataLoad = (
    /// <summary>Keine Datei: Die Ablage beginnt leer und darf schreiben.</summary>
    Missing,
    /// <summary>Gelesen.</summary>
    Loaded,
    /// <summary>Inhalt unbrauchbar und als .defekt beiseitegelegt: Die Ablage beginnt leer und darf
    /// schreiben.</summary>
    Renewed,
    /// <summary>Vorhanden, aber nicht gelesen (gesperrt, Lesefehler, Fehler im Leser) oder nicht
    /// beiseitezulegen: Die Ablage beginnt leer und darf die Datei nicht überschreiben.</summary>
    Kept);

  /// <summary>Übernimmt den Text in die Ablage; False, wenn er unbrauchbar ist (kein gültiges JSON, falsche
  /// Form). Einzelne unbrauchbare Einträge überspringt die Ablage selbst.</summary>
  TAtlasDataParse = reference to function(const AText: string): Boolean;

  TAtlasDataFile = record
  public const
    cDefectExtension = '.defekt';
  public
    /// <summary>Liest AFileName und gibt den Text an AParse. AKind benennt die Ablage im Protokoll
    /// (z. B. 'Favoriten'); Pfade stehen nie darin.</summary>
    class function Load(const AFileName, AKind: string; const AParse: TAtlasDataParse): TAtlasDataLoad; static;
    /// <summary>Load für eine Ablage: AReset leert sie vorher und, wenn nichts geladen wurde, danach wieder
    /// (AParse kann halb gefüllt haben). AKept ist AFileName, wenn die Datei nicht geschrieben werden darf (für
    /// WriteUnlessKept), sonst ''.</summary>
    class function LoadInto(const AFileName, AKind: string; const AParse: TAtlasDataParse; const AReset: TProc;
      out AKept: string): TAtlasDataLoad; static;
    /// <summary>Darf die Ablage nach diesem Ergebnis von Load die Datei schreiben? Nur nicht bei Kept.</summary>
    class function Writable(ALoad: TAtlasDataLoad): Boolean; static;
    /// <summary>Text der Datei, UTF-8 mit oder ohne BOM. False, wenn sie fehlt, nicht lesbar oder kein gültiges
    /// UTF-8 ist.</summary>
    class function TryRead(const AFileName: string; out AText: string): Boolean; static;
    /// <summary>Änderungszeit der Datei; 0, wenn sie fehlt.</summary>
    class function ChangedOn(const AFileName: string): TDateTime; static;
    /// <summary>Schreibt AText als UTF-8 ohne BOM und ersetzt die Datei atomar; legt den Ordner an. Fehler
    /// (Ordner, Datei von einem anderen Programm gesperrt) als Ausnahme.</summary>
    class procedure Write(const AFileName, AText: string); static;
    /// <summary>Schreibt wie Write, außer AFileName ist AKept (die Datei, die Load stehen ließ); False dann.
    /// </summary>
    class function WriteUnlessKept(const AFileName, AKept, AText: string): Boolean; static;
    /// <summary>Löscht AFileName, wenn es sie gibt; gesperrt oder schon fort zählt nicht als Fehler (eine Datei
    /// für andere Prozesse, die beim Beenden wegsoll; Reste räumt der nächste Start weg).</summary>
    class procedure RemoveQuietly(const AFileName: string); static;
    /// <summary>Benennt AFileName in AFileName + DefectExtension um (eine ältere .defekt-Datei wird in einem
    /// Schritt ersetzt) und protokolliert es mit AKind und AReason. False, wenn es nicht ging; das steht dann
    /// auch im Protokoll, außer die Datei ist inzwischen fort (ein anderer Leser hat sie beiseitegelegt).
    /// </summary>
    class function SetAside(const AFileName, AKind, AReason: string): Boolean; static;
    /// <summary>Protokolliert, dass die Datei der Art AKind nicht geschrieben werden konnte, einmal je Art und
    /// Sitzung: die Klasse der Ausnahme, deren Meldung den Pfad enthalten kann; bei EAtlasTextFileError (ohne
    /// Pfad) auch die Meldung.</summary>
    class procedure ReportNotWritten(const AKind: string; AE: Exception); static;
    /// <summary>Vergisst, welche Arten schon als nicht lesbar bzw. nicht geschrieben gemeldet sind (für Tests).
    /// </summary>
    [TestSeam]
    class procedure ForgetReports; static;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  Atlas.Text.Encoding,
  Atlas.Text.Files,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Diagnostics.Guard;

const
  // Protokoll- und Ausnahmetexte (nie übersetzt).
  cInvalidContent = 'kein gültiger Inhalt';
  cNoFolder = 'Ordner der Datendatei lässt sich nicht anlegen';

var
  ReportLock: TCriticalSection;
  /// <summary>Schon gemeldet: "k:" + Art für nicht lesbare, "w:" + Art für nicht geschriebene Dateien.</summary>
  Reported: TStringList;

/// <summary>Schreibt AText ins Protokoll, wenn AKey in dieser Sitzung noch nicht gemeldet ist.</summary>
procedure LogOnce(const AKey, AText: string);
var
  mFirst: Boolean;
begin
  ReportLock.Enter;
  try
    mFirst := Reported.IndexOf(AKey) < 0;
    if mFirst then
    begin
      Reported.Add(AKey);
    end;
  finally
    ReportLock.Leave;
  end;
  if mFirst then
  begin
    TAtlasGuard.Log(AText);
  end;
end;

/// <summary>Text aus ABytes; False (AText leer), wenn sie kein gültiges UTF-8 sind: TEncoding.UTF8 wirft dann in
/// Delphi eine Ausnahme, und die ginge am Aufrufer vorbei (#4696).</summary>
function Decoded(const ABytes: TBytes; out AText: string): Boolean;
begin
  AText := '';
  Result := TTextEncodingProbe.IsValidUtf8(ABytes, 0);
  if Result then
  begin
    AText := TTextEncodingProbe.DecodeUtf8(ABytes);
  end;
end;

/// <summary>Eine Zeile, dass die Datei der Art AKind unverändert bleibt.</summary>
procedure LogKept(const AKind, AReason: string);
begin
  LogOnce('k:' + AKind, Format('Datendatei %s: %s; sie bleibt in dieser Sitzung unverändert', [AKind, AReason]));
end;

{ TAtlasDataFile }

class function TAtlasDataFile.Load(const AFileName, AKind: string; const AParse: TAtlasDataParse): TAtlasDataLoad;
var
  mBytes: TBytes;
  mText, mReason: string;
begin
  if not TAtlasTextFile.TryReadAllBytes(AFileName, mBytes) then
  begin
    // Zwischen Prüfen und Öffnen gelöscht: wie ohne Datei.
    if not FileExists(AFileName) then
    begin
      Exit(TAtlasDataLoad.Missing);
    end;
    LogKept(AKind, 'gesperrt oder nicht lesbar');
    Exit(TAtlasDataLoad.Kept);
  end;
  try
    if Decoded(mBytes, mText) and AParse(mText) then
    begin
      Exit(TAtlasDataLoad.Loaded);
    end;
  except
    // Eine Ausnahme kann am Inhalt oder am Leser liegen: Die Datei bleibt, wie sie ist. Nur die Klasse, die
    // Meldung könnte Inhalt der Datei enthalten.
    on E: Exception do
    begin
      LogKept(AKind, 'Fehler beim Lesen (' + E.ClassName + ')');
      Exit(TAtlasDataLoad.Kept);
    end;
  end;
  mReason := cInvalidContent;
  if Decoded(mBytes, mText) and (Trim(mText) = '') then
  begin
    mReason := 'leer';
  end;
  // Fort: Ein zweiter Leser (anderer Thread, zweite IDE) hat sie eben beiseitegelegt.
  if SetAside(AFileName, AKind, mReason) or not FileExists(AFileName) then
  begin
    Result := TAtlasDataLoad.Renewed;
  end
  else
  begin
    Result := TAtlasDataLoad.Kept;
  end;
end;

class function TAtlasDataFile.LoadInto(const AFileName, AKind: string; const AParse: TAtlasDataParse;
  const AReset: TProc; out AKept: string): TAtlasDataLoad;
begin
  AReset();
  AKept := '';
  Result := Load(AFileName, AKind, AParse);
  if not Writable(Result) then
  begin
    AKept := AFileName;
  end;
  if Result <> TAtlasDataLoad.Loaded then
  begin
    AReset();
  end;
end;

class function TAtlasDataFile.Writable(ALoad: TAtlasDataLoad): Boolean;
begin
  Result := ALoad <> TAtlasDataLoad.Kept;
end;

class function TAtlasDataFile.TryRead(const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
begin
  AText := '';
  // Fehlt, gesperrt (der Compiler oder eine zweite IDE schreibt gerade) oder Lesefehler; Load unterscheidet das
  // über FileExists. Ohne Ausnahme: Die IDE sammelt bei jeder den Stapel, mitten in einem Build spürbar.
  Result := TAtlasTextFile.TryReadAllBytes(AFileName, mBytes) and Decoded(mBytes, AText);
end;

class function TAtlasDataFile.ChangedOn(const AFileName: string): TDateTime;
begin
  if not FileAge(AFileName, Result) then
  begin
    Result := 0;
  end;
end;

class procedure TAtlasDataFile.Write(const AFileName, AText: string);
var
  mFolder: string;
begin
  mFolder := ExtractFileDir(AFileName);
  if (mFolder <> '') and not ForceDirectories(mFolder) then
  begin
    raise EInOutError.Create(cNoFolder);
  end;
  TAtlasTextFile.Replace(AFileName, TEncoding.UTF8.GetBytes(AText));
end;

class function TAtlasDataFile.WriteUnlessKept(const AFileName, AKept, AText: string): Boolean;
begin
  Result := not TPathKeys.Same(AFileName, AKept);
  if Result then
  begin
    TAtlasDataFile.Write(AFileName, AText);
  end;
end;

class procedure TAtlasDataFile.RemoveQuietly(const AFileName: string);
begin
  // Gesperrt oder gerade fort: Die Datei bleibt bis zum nächsten Aufräumen.
  TTextFiles.DeleteQuietly(AFileName);
end;

class function TAtlasDataFile.SetAside(const AFileName, AKind, AReason: string): Boolean;
var
  mTarget: string;
begin
  mTarget := AFileName + cDefectExtension;
  // Eine ältere beiseitegelegte Datei wird in einem Schritt ersetzt: Die jüngere hat den neueren Stand. Erst
  // löschen, dann umbenennen konnte zwei Lesern die eben beiseitegelegte Datei kosten.
  Result := TAtlasTextFile.MoveReplacing(AFileName, mTarget);
  if Result then
  begin
    TAtlasGuard.Log(Format('Datendatei %s: %s; beiseitegelegt als *%s, Atlas beginnt sie neu',
      [AKind, AReason, cDefectExtension]));
  end
  else if FileExists(AFileName) then
  begin
    LogKept(AKind, AReason + ', lässt sich nicht beiseitelegen');
  end;
end;

class procedure TAtlasDataFile.ReportNotWritten(const AKind: string; AE: Exception);
var
  mReason: string;
begin
  mReason := AE.ClassName;
  if AE is EAtlasTextFileError then
  begin
    mReason := mReason + ': ' + TAtlasGuard.SafeMessage(AE.Message);
  end;
  LogOnce('w:' + AKind, Format('Datendatei %s nicht gespeichert (%s)', [AKind, mReason]));
end;

class procedure TAtlasDataFile.ForgetReports;
begin
  ReportLock.Enter;
  try
    Reported.Clear;
  finally
    ReportLock.Leave;
  end;
end;

initialization
  ReportLock := TCriticalSection.Create;
  Reported := TStringList.Create;
  Reported.CaseSensitive := False;

finalization
  FreeAndNil(Reported);
  FreeAndNil(ReportLock);

end.
