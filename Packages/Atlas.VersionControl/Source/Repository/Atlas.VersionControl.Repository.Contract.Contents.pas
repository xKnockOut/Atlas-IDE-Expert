/// <summary>Inhalte vieler Dateien aus dem Repository oder dem Staging-Bereich mit wenigen Aufrufen.</summary>
/// <remarks>
/// Für Vorschläge über alle Änderungen einer Arbeitskopie: Ein Prozess je Datei dauert bei Hunderten Dateien unter
/// Windows länger als das Zeitlimit des Servers. Nur Git bietet die Schnittstelle an; Aufrufer lesen über
/// Atlas.VersionControl.Repository.Contents, das sonst Datei für Datei liest.</remarks>
unit Atlas.VersionControl.Repository.Contract.Contents;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Gesuchter Stand einer Datei.</summary>
  TAtlasVcsContentAsk = record
    /// <summary>Vollständiger Pfad, geschrieben wie in der Versionsverwaltung.</summary>
    FileName: string;
    /// <summary>Revision wie bei IAtlasVersionControl.FileAt ('' = HEAD bzw. BASE); ohne Bedeutung mit Staged.
    /// </summary>
    Revision: string;
    /// <summary>Inhalt aus dem Staging-Bereich?</summary>
    Staged: Boolean;
    /// <summary>AFileName in der Revision ARevision.</summary>
    class function InRevision(const AFileName, ARevision: string): TAtlasVcsContentAsk; static;
    /// <summary>AFileName im Staging-Bereich.</summary>
    class function InIndex(const AFileName: string): TAtlasVcsContentAsk; static;
  end;

  /// <summary>Gelesener Stand einer Datei.</summary>
  TAtlasVcsContent = record
    /// <summary>Gibt es die Datei in diesem Stand? Ein Submodul hat keinen Inhalt.</summary>
    Found: Boolean;
    /// <summary>Größer als erlaubt? Dann fehlt Bytes.</summary>
    TooLarge: Boolean;
    /// <summary>Inhalt, wie er abgelegt ist: ohne Filter von Git und ohne Umwandlung der Zeilenenden.</summary>
    Bytes: TBytes;
  end;

  /// <summary>Liest viele Dateien gebündelt. Startet Prozesse: nur aus einem Hintergrund-Thread aufrufen.</summary>
  IAtlasVcsContents = interface
    ['{8E4C1A72-3B95-4D06-9F2E-7A5D60C8B413}']
    /// <summary>Inhalte zu AAsks in derselben Reihenfolge, je Datei höchstens AMaxBytes (0: nur, ob es sie gibt). Nicht
    /// Ok, wenn die Versionsverwaltung scheitert oder zu lange braucht; eine Datei, die es nicht gibt, ist kein
    /// Fehler.</summary>
    function Contents(const AAsks: TArray<TAtlasVcsContentAsk>; AMaxBytes: Integer;
      out AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
  end;

implementation

{ TAtlasVcsContentAsk }

class function TAtlasVcsContentAsk.InRevision(const AFileName, ARevision: string): TAtlasVcsContentAsk;
begin
  Result.FileName := AFileName;
  Result.Revision := ARevision;
  Result.Staged := False;
end;

class function TAtlasVcsContentAsk.InIndex(const AFileName: string): TAtlasVcsContentAsk;
begin
  Result.FileName := AFileName;
  Result.Revision := '';
  Result.Staged := True;
end;

end.
