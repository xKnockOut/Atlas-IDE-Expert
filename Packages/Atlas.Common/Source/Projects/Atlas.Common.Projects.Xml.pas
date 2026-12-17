/// <summary>Öffentlicher Zugang zum kleinen XML-Leser der Projektdateien für Units außerhalb von Projects.</summary>
/// <remarks>
/// Öffentlicher Zugang zum kleinen XML-Leser der Projektdateien (Atlas.Common.Projects.Internals.Xml) für Units
/// außerhalb von Projects, z. B. die Auswertung der XML-Ausgabe von dcc (#2996). Die Typen sind dieselben; der Leser
/// kennt weder Namensräume noch MSXML und läuft unter Windows und Linux gleich.</remarks>
unit Atlas.Common.Projects.Xml;

interface

uses
  Atlas.Common.Projects.Internals.Xml;

type
  EXmlError = Atlas.Common.Projects.Internals.Xml.EXmlError;
  TXmlElement = Atlas.Common.Projects.Internals.Xml.TXmlElement;
  TXmlReader = Atlas.Common.Projects.Internals.Xml.TXmlReader;

implementation

end.
