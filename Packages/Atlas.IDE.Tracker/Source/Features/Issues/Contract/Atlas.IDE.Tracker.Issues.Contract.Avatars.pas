/// <summary>Bilder von Personen aus dem Tracker (#2455): Vertrag zwischen Zwischenspeicher und Zeichner.</summary>
unit Atlas.IDE.Tracker.Issues.Contract.Avatars;

interface

uses
  System.SysUtils;

const
  /// <summary>Längste erlaubte Kante eines Bildes in Bildpunkten. Dekodiert wird im Hauptthread; gebraucht wird ein
  /// kleiner Kreis.</summary>
  cAtlasAvatarMaxEdge = 1024;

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

implementation

end.
