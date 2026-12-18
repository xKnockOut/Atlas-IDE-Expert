/// <summary>Attribute AtlasDebugDisplay und AtlasDebugChildren für die eigene Wertdarstellung beim Debuggen mit
/// Atlas (#854). Vorlage zum Kopieren ins eigene Projekt; Atlas liest die Attribute aus dem Quelltext, zur Laufzeit
/// tun sie nichts.</summary>
unit Atlas.Debug.Attributes;

// Attribute für die eigene Wertdarstellung beim Debuggen mit Atlas (#854).
// Diese Unit ins eigene Projekt kopieren (oder ihren Ordner in den Suchpfad
// aufnehmen) und über den Typ schreiben:
//
//   uses Atlas.Debug.Attributes;
//
//   type
//     [AtlasDebugDisplay('{Name}, {Ort} (Nr {Nr})')]
//     [AtlasDebugChildren('Name, Ort, Saldo')]
//     TKunde = class
//       ...
//
// Atlas liest die Attribute aus dem Quelltext; zur Laufzeit tun sie nichts.
// Ohne Abhängigkeit im Code geht es auch mit einem Kommentar direkt über dem
// Typ: // atlas-debug: '{Name}, {Ort}' und // atlas-debug-children: Name, Ort.
// Nur System, übersetzt mit Delphi 12 und neuer.

interface

type
  /// <summary>Vorlage für die Darstellung im Debugger: {Feld}, {Eigenschaft}, {Liste.Count}, {Betrag:0.00}.
  /// </summary>
  AtlasDebugDisplayAttribute = class(TCustomAttribute)
  private
    FTemplate: string;
  public
    /// <summary>Attribut mit der Vorlage ATemplate, etwa '{Name}, {Ort} (Nr {Nr})'.</summary>
    constructor Create(const ATemplate: string);
    /// <summary>Vorlage wie im Konstruktor übergeben; die Platzhalter in geschweiften Klammern setzt Atlas beim
    /// Debuggen ein.</summary>
    property Template: string read FTemplate;
  end;

  /// <summary>Unterelemente beim Aufklappen im Atlas-Ansichtsfenster, kommagetrennt.</summary>
  AtlasDebugChildrenAttribute = class(TCustomAttribute)
  private
    FNames: string;
  public
    /// <summary>Attribut mit den Namen der Unterelemente, kommagetrennt wie 'Name, Ort, Saldo'.</summary>
    constructor Create(const ANames: string);
    /// <summary>Namen der Unterelemente wie im Konstruktor übergeben, kommagetrennt und nicht zerlegt.</summary>
    property Names: string read FNames;
  end;

implementation

{ AtlasDebugDisplayAttribute }

constructor AtlasDebugDisplayAttribute.Create(const ATemplate: string);
begin
  inherited Create;
  FTemplate := ATemplate;
end;

{ AtlasDebugChildrenAttribute }

constructor AtlasDebugChildrenAttribute.Create(const ANames: string);
begin
  inherited Create;
  FNames := ANames;
end;

end.
