/// <summary>Sperren für Server und Plugin: Felder unter der Sperre ihres Besitzers lesen (Getter, die nur ein Feld
/// unter einer TCriticalSection oder einem Monitor kopieren oder Einträge zählen, schreiben das mit einer Zeile statt
/// Enter/try/finally/Leave) und Sperrobjekte für Daten anlegen, die ein ganzer Prozess teilt.</summary>
unit Atlas.Text.Locked;

interface

uses
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections;

type
  TTextLocked = class
  public
    /// <summary>Kopie von AField, gelesen unter ALock. AField als var, damit die Kopie erst unter der Sperre
    /// entsteht.</summary>
    class function Read<T>(ALock: TCriticalSection; var AField: T): T; static;
    /// <summary>Wie Read, mit dem Monitor von ALock als Sperre.</summary>
    class function ReadMonitored<T>(ALock: TObject; var AField: T): T; static;
    /// <summary>Zahl der Einträge von AEntries, gelesen unter dem Monitor von ALock.</summary>
    class function CountMonitored<TKey, TValue>(ALock: TObject; AEntries: TDictionary<TKey, TValue>): Integer;
      static;
    /// <summary>Wartet, bis der Arbeiter AWorker endet; nil = es lief keiner. Gelesen wird AWorker unter dem Monitor
    /// von ALock, gewartet ohne ihn, damit der Arbeiter sein Ergebnis unter derselben Sperre ablegen kann. Freigeben
    /// darf AWorker nur der Aufrufer oder wer ihn startet, und erst nach dem Ende.</summary>
    class procedure WaitForWorker(ALock: TObject; var AWorker: TThread); static;
  end;

  /// <summary>Sperrobjekte für TMonitor, die Daten des ganzen Prozesses schützen (Unit- und Klassenvariablen,
  /// gemeinsame Dienste) und bis zum Programmende leben.</summary>
  TAtlasSharedLock = record
  public
    /// <summary>Neues Sperrobjekt, dessen Monitor-Datensatz schon besteht. TMonitor legt ihn sonst beim ersten
    /// Sperren an, in dem Thread, der zufällig zuerst sperrt, und hält ihn bis zur Freigabe des Objekts. So belegt
    /// keine Sperrung im Betrieb Speicher, und Speicher- wie Zeitmessungen eines ersten Aufrufs zeigen nur dessen
    /// eigene Arbeit. Gemeinsame Sperren entstehen deshalb nur hier; freigegeben wird mit Free.</summary>
    class function New: TObject; static;
  end;

implementation

{ TTextLocked }

class function TTextLocked.Read<T>(ALock: TCriticalSection; var AField: T): T;
begin
  ALock.Enter;
  try
    Result := AField;
  finally
    ALock.Leave;
  end;
end;

class function TTextLocked.ReadMonitored<T>(ALock: TObject; var AField: T): T;
begin
  TMonitor.Enter(ALock);
  try
    Result := AField;
  finally
    TMonitor.Exit(ALock);
  end;
end;

class function TTextLocked.CountMonitored<TKey, TValue>(ALock: TObject;
  AEntries: TDictionary<TKey, TValue>): Integer;
begin
  TMonitor.Enter(ALock);
  try
    Result := AEntries.Count;
  finally
    TMonitor.Exit(ALock);
  end;
end;

class procedure TTextLocked.WaitForWorker(ALock: TObject; var AWorker: TThread);
var
  mWorker: TThread;
begin
  mWorker := ReadMonitored<TThread>(ALock, AWorker);
  if mWorker <> nil then
  begin
    mWorker.WaitFor;
  end;
end;

{ TAtlasSharedLock }

class function TAtlasSharedLock.New: TObject;
begin
  Result := TObject.Create;
  TMonitor.Enter(Result);
  TMonitor.Exit(Result);
end;

end.
