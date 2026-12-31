/// <summary>Bilder von Personen aus dem Tracker (#2455): Vertrag zwischen Zwischenspeicher und Zeichner.</summary>
unit Atlas.IDE.Tracker.Issues.Contract.Avatars;

interface

uses
  System.SysUtils;

const
  /// <summary>Längste erlaubte Kante eines Bildes in Bildpunkten. Dekodiert wird im Hauptthread; gebraucht wird ein
  /// kleiner Kreis.</summary>
  cAtlasAvatarMaxEdge = 1024;
  /// <summary>Größte erlaubte Bilddatei in Bytes.</summary>
  cAtlasAvatarMaxBytes = 256 * 1024;

type
  /// <summary>Bilder zu den Adressen aus TAtlasTrackerUser.Avatar. Nur im Hauptthread; nie eine Abfrage im Aufruf
  /// selbst.</summary>
  IAtlasAvatars = interface
    ['{E4A0B8D7-6C15-4932-BF7A-2C98D31F5E60}']
    /// <summary>Bilddatei (PNG, JPEG, GIF) zu AUrl aus dem Speicher, am Kopf geprüft: keine Kante länger als
    /// cAtlasAvatarMaxEdge. False: noch nicht da, das Laden im Hintergrund ist angestoßen, bzw. vergeblich versucht.
    /// </summary>
    function TryGet(const AUrl: string; out AData: TBytes): Boolean;
    /// <summary>AChanged im Hauptthread mit der Adresse rufen, sobald ein Bild eintrifft; liefert den Griff zum
    /// Abmelden.</summary>
    function Subscribe(const AChanged: TProc<string>): Integer;
    /// <summary>Den Empfänger mit dem Griff AHandle abmelden.</summary>
    procedure Unsubscribe(AHandle: Integer);
  end;

  /// <summary>Bild AUrl laden; läuft im Hintergrund. False ohne Antwort. Das Token darf nur mit, wenn
  /// TAtlasAvatars.NeedsToken es erlaubt.</summary>
  TAtlasAvatarDownload = reference to function(const AUrl: string; out AData: TBytes): Boolean;

  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread, auch nach einer Ausnahme in AWork (nicht mehr nach
  /// dem Anhalten); False, wenn nichts startet.</summary>
  TAtlasAvatarRun = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was der Speicher von außen braucht; alle gesetzt.</summary>
  TAtlasAvatarHooks = record
    /// <summary>Netz.</summary>
    Download: TAtlasAvatarDownload;
    /// <summary>Hintergrund.</summary>
    Run: TAtlasAvatarRun;
    /// <summary>Jetzt in UTC.</summary>
    Now: TFunc<TDateTime>;
  end;

  /// <summary>Holt die Bilder im Hintergrund und bricht laufende Anfragen ab. Nur im Hauptthread.</summary>
  IAtlasAvatarLoader = interface
    ['{5B0C3E71-9D42-4A68-8E1F-6A27C4D9B053}']
    /// <summary>Haken für den Speicher der Bilder; ANow liefert die Zeit in UTC.</summary>
    function Hooks(const ANow: TFunc<TDateTime>): TAtlasAvatarHooks;
    /// <summary>Adressen und Tracker neu lesen (Einstellungen geändert).</summary>
    procedure Forget;
    /// <summary>Laufende Anfrage abbrechen; danach lädt nichts mehr.</summary>
    procedure Stop;
  end;

implementation

end.
