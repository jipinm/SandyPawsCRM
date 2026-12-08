import { useCallback, useState } from 'react';
import { httpClient } from '../shared/httpClient.js';
import { teamForDepartment } from '../features/postbooking/model.js';

const stageMap = {
  PendingReview: 'PendingReview',
  AwaitingDownPayment: 'AwaitingDownPayment',
  OperationsActive: 'Active',
  NotHandedOver: 'NotHandedOver',
};

const nextVaccineStatus = {
  Unconfirmed: 'Pending',
  Pending: 'Completed',
  Completed: 'Unconfirmed',
};

const travelModes = {
  InCabin: 'cabin',
  ExcessBaggage: 'baggage',
  ManifestCargo: 'cargo',
  PrivateJet: 'jet',
  LandTransport: 'land',
};

export function findBreedId(breeds, pet) {
  const breed = breeds.find((entry) =>
    entry.PetType.toLowerCase() === pet.type.toLowerCase() &&
    entry.BreedName === pet.breed);
  return breed?.BreedId ?? null;
}

function localDateTime(value) {
  if (!value) return '';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) throw new Error('The Post-Booking API returned an invalid date.');
  const pad = (part) => String(part).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

function auditRecord(at, by) {
  return at ? { at: localDateTime(at), by: by || '' } : null;
}

function mapPostBookingData(data) {
  const keys = ['items', 'pets', 'journeys', 'journeyPets', 'legs', 'landDetails', 'visits', 'visitPets', 'checkins', 'transfers', 'transferPets', 'receivers', 'tasks'];
  for (const key of keys) {
    if (!Array.isArray(data?.[key])) throw new Error(`The Post-Booking API returned invalid ${key} records.`);
  }

  const groupBy = (records, key) => {
    const groups = new Map();
    for (const record of records) {
      if (!groups.has(record[key])) groups.set(record[key], []);
      groups.get(record[key]).push(record);
    }
    return groups;
  };
  const petsByPreBooking = groupBy(data.pets, 'PreBookingId');
  const journeysByCase = groupBy(data.journeys, 'PostBookingId');
  const journeyPetsByJourney = groupBy(data.journeyPets, 'JourneyId');
  const legsByJourney = groupBy(data.legs, 'JourneyId');
  const landByJourney = new Map(data.landDetails.map((record) => [record.JourneyId, record]));
  const visitsByCase = groupBy(data.visits, 'PostBookingId');
  const visitPetsByVisit = groupBy(data.visitPets, 'MoccaeVisitId');
  const checkinsByJourney = new Map(data.checkins.map((record) => [record.JourneyId, record]));
  const transfersByCheckin = groupBy(data.transfers, 'FlightDayCheckInId');
  const transferPetsByTransfer = groupBy(data.transferPets, 'AirportTransferId');
  const receiversByJourney = new Map(data.receivers.map((record) => [record.JourneyId, record]));
  const tasksByCase = groupBy(data.tasks, 'PostBookingId');

  return data.items.map((row) => {
    const mode = travelModes[row.TravelMode];
    if (!mode) throw new Error(`Unsupported database travel mode: ${row.TravelMode}.`);
    const pets = (petsByPreBooking.get(row.PreBookingId) ?? []).reduce((result, pet) => {
      let mapped = result.find((entry) => entry.id === pet.PetId);
      if (!mapped) {
        mapped = {
          id: pet.PetId,
          name: pet.PetName || '',
          type: String(pet.PetType || '').toLowerCase(),
          breed: pet.BreedName || '',
          vaccines: [],
        };
        result.push(mapped);
      }
      if (pet.VaccineName) mapped.vaccines.push({ name: pet.VaccineName, status: pet.Status || '' });
      return result;
    }, []);
    const petIndex = new Map(pets.map((pet, index) => [pet.id, String(index)]));
    const tasks = (tasksByCase.get(row.PostBookingId) ?? []).map((task) => ({
      id: task.TaskId,
      type: task.TaskType,
      team: teamForDepartment(task.AssignedTeam),
      assignee: task.AssignedToUserId ? String(task.AssignedToUserId) : '',
      assigneeName: task.AssigneeName || '',
      status: task.TaskStatus === 'InProgress' ? 'In progress' : task.TaskStatus,
      started: localDateTime(task.StartedAt),
      completed: localDateTime(task.CompletedAt),
      assignedAt: localDateTime(task.AssignedAt),
    }));

    const journeys = (journeysByCase.get(row.PostBookingId) ?? []).map((journey) => {
      const legs = (legsByJourney.get(journey.JourneyId) ?? []).map((leg) => ({
        id: leg.FlightLegId,
        flight: leg.FlightNumber || '',
        carrier: leg.CarrierName || '',
        from: leg.DepartureAirportCode || '',
        to: leg.ArrivalAirportCode || '',
        depart: localDateTime(leg.ScheduledDepartureAt),
        arrive: localDateTime(leg.ScheduledArrivalAt),
      }));
      const checkin = checkinsByJourney.get(journey.JourneyId);
      const transfer = checkin ? (transfersByCheckin.get(checkin.FlightDayCheckInId) ?? [])[0] : null;
      const transferPetRows = transfer ? (transferPetsByTransfer.get(transfer.AirportTransferId) ?? []) : [];
      const receiver = receiversByJourney.get(journey.JourneyId);
      const land = landByJourney.get(journey.JourneyId);
      return {
        id: journey.JourneyId,
        pets: (journeyPetsByJourney.get(journey.JourneyId) ?? [])
          .map((entry) => petIndex.get(entry.PetId)).filter((index) => index !== undefined),
        booked: legs.length > 0,
        month: journey.PlannedTravelMonth && journey.PlannedTravelYear
          ? `${journey.PlannedTravelYear}-${String(journey.PlannedTravelMonth).padStart(2, '0')}` : '',
        country: journey.DestinationCountryCode || '',
        city: journey.DestinationCity || '',
        zone: journey.DestinationTimeZone || '',
        origin: journey.OriginAirportCode || '',
        destination: journey.FinalDestinationAirportCode || '',
        awb: journey.AirWaybillNumber || '',
        ticket: journey.PassengerTicketNumber || '',
        cargoType: journey.CargoFlightType || '',
        vehicle: journey.LandVehicleType || '',
        roadOrigin: land?.DepartureLocation || '',
        roadDestination: land?.ArrivalLocation || '',
        roadDepart: localDateTime(land?.ScheduledDepartureAt),
        roadArrive: localDateTime(land?.ScheduledArrivalAt),
        flight: legs[0]?.flight || '',
        carrier: legs[0]?.carrier || '',
        departure: legs[0]?.depart || '',
        arrival: legs.at(-1)?.arrive || '',
        legs,
        checkin: checkin ? {
          confirmation: checkin.ClientConfirmationStatus,
          confirmedAt: localDateTime(checkin.ClientConfirmedAt),
          assistance: checkin.AirportAssistanceRequired === null ? '' : checkin.AirportAssistanceRequired ? 'Yes' : 'No',
          taxi: checkin.TaxiRequired === null ? '' : checkin.TaxiRequired ? 'Yes' : 'No',
          cargoChoice: checkin.CargoCheckInChoice === 'SandyPawsPickup'
            ? 'SandyPaws pickup'
            : checkin.CargoCheckInChoice === 'ClientSelfCheckIn' ? 'Client self-check-in' : '',
          task: transfer?.TaskId ? String(transfer.TaskId) : '',
          pickupAt: localDateTime(transfer?.ScheduledPickupAt),
          pickup: transfer?.PickupAddress || '',
          terminal: transfer?.DropOffTerminal || '',
          travellers: transfer?.TravellerCount == null ? '' : String(transfer.TravellerCount),
          luggage: transfer?.LuggageCount == null ? '' : String(transfer.LuggageCount),
          transferPets: transferPetRows.map((entry) => petIndex.get(entry.PetId)).filter((index) => index !== undefined),
          crate: Object.fromEntries(transferPetRows
            .filter((entry) => petIndex.has(entry.PetId))
            .map((entry) => [petIndex.get(entry.PetId), entry.TravelCrateSize || ''])),
        } : null,
        receiver: receiver ? {
          choice: receiver.PickupChoice === 'AgentPickup' ? 'Agent pickup' : 'Client pickup',
          agent: receiver.AgentId ? String(receiver.AgentId) : '',
          status: receiver.AgentPickupStatus || 'Pending',
          respondedAt: localDateTime(receiver.AgentRespondedAt),
          responseFor: localDateTime(receiver.PickupResponseForArrivalAt),
          departureStatus: receiver.DepartureContactStatus || 'Pending',
          notifiedAt: localDateTime(receiver.AgentNotifiedOfDepartureAt),
          availability: receiver.AvailabilityNotes || '',
        } : null,
      };
    });

    const visits = (visitsByCase.get(row.PostBookingId) ?? []).map((visit) => {
      const pickup = visit.PickupAddress || '';
      const returnAddress = visit.ReturnAddress || '';
      return {
        id: visit.MoccaeVisitId,
        arrangement: visit.VisitArrangement === 'SandyPawsTaxi' ? 'PRO Pickup' : 'Client visit',
        confirmation: visit.ClientConfirmationStatus,
        appointment: localDateTime(visit.ScheduledAt),
        task: visit.TaskId ? String(visit.TaskId) : '',
        pickedUp: localDateTime(visit.ActualPetPickupAt),
        returned: localDateTime(visit.ActualPetReturnedAt),
        arrived: localDateTime(visit.ClientArrivedAt),
        exited: localDateTime(visit.ClientExitedAt),
        pickup,
        returnAddress,
        sameAddress: Boolean(pickup && pickup === returnAddress),
        pets: Object.fromEntries((visitPetsByVisit.get(visit.MoccaeVisitId) ?? [])
          .filter((entry) => petIndex.has(entry.PetId))
          .map((entry) => [petIndex.get(entry.PetId), {
            approval: entry.ApprovalStatus === 'NotApproved' ? 'Not approved' : entry.ApprovalStatus,
            inspected: localDateTime(entry.InspectionCompletedAt),
            decision: localDateTime(entry.DecisionAt),
            inspectionNotes: entry.Notes || '',
          }])),
      };
    });

    const stage = {
      PendingReview: 0,
      AwaitingDownPayment: 1,
      OperationsActive: 2,
    }[row.WorkflowStatus];
    if (stage === undefined) throw new Error(`Unsupported Post-Booking workflow status: ${row.WorkflowStatus}.`);

    return {
      id: row.CaseRef,
      postBookingId: row.PostBookingId,
      preBookingId: row.PreBookingId,
      pre: `PB-${row.PreBookingId}`,
      clientId: row.ClientId,
      client: [row.ClientName, row.ClientEmail, row.ClientPhoneNumber, row.ClientAddress],
      mode,
      stage,
      approved: auditRecord(row.ApprovedAt, row.ApprovedBy),
      paid: auditRecord(row.DownPaymentConfirmedAt, row.PaidBy),
      pets,
      journeys,
      visits,
      tasks,
    };
  });
}

export function useBookingStore() {
  const [bookings, setBookings] = useState([]);
  const [clients, setClients] = useState([]);
  const [postCases, setPostCases] = useState([]);
  const [postCatalogs, setPostCatalogs] = useState({ staff: [], agents: [], holidays: [] });
  const [dashboard, setDashboard] = useState(null);
  const [catalog, setCatalog] = useState({ breeds: [], vaccines: [], breedVaccines: [] });
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState('');
  const [loaded, setLoaded] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    setLoadError('');
    try {
      const [prebookings, catalogs, dashboardData, postBookings, postCatalogsData] = await Promise.all([
        httpClient.get('/prebookings'),
        httpClient.get('/prebookings/catalogs'),
        httpClient.get('/dashboard'),
        httpClient.get('/postbookings'),
        httpClient.get('/postbookings/catalogs'),
      ]);
      if (!Array.isArray(prebookings?.items) || !Array.isArray(prebookings?.pets)) {
        throw new Error('The Pre-Booking API returned an invalid response.');
      }
      if (!Array.isArray(catalogs?.breeds) || !Array.isArray(catalogs?.vaccines) || !Array.isArray(catalogs?.breedVaccines)) {
        throw new Error('The reference data API returned an invalid response.');
      }
      if (!dashboardData?.tiles || !Array.isArray(dashboardData.needsAttention)
        || !Array.isArray(dashboardData.todayUpcoming) || !Array.isArray(dashboardData.monthPlanned)) {
        throw new Error('The dashboard API returned an invalid response.');
      }
      const mappedPostCases = mapPostBookingData(postBookings);
      if (!Array.isArray(postCatalogsData?.staff) || !Array.isArray(postCatalogsData?.agents)
        || !Array.isArray(postCatalogsData?.holidays)) {
        throw new Error('The Post-Booking catalogs API returned an invalid response.');
      }

      const petsByBooking = new Map();
      for (const pet of prebookings.pets) {
        if (!petsByBooking.has(pet.PreBookingId)) petsByBooking.set(pet.PreBookingId, []);
        petsByBooking.get(pet.PreBookingId).push(pet);
      }
      const mappedClients = [];
      const mapped = prebookings.items.map((item) => {
        if (!mappedClients.some((client) => client.id === item.ClientId)) {
          mappedClients.push({
            id: item.ClientId,
            name: item.ClientName,
            phone: item.ClientPhoneNumber,
            email: item.ClientEmail,
            address: item.ClientAddress,
          });
        }
        const rows = petsByBooking.get(item.PreBookingId) ?? [];
        const grouped = new Map();
        for (const row of rows) {
          if (!grouped.has(row.PetId)) {
            grouped.set(row.PetId, {
              id: row.PetId,
              name: row.PetName || '',
              type: row.PetType.toLowerCase(),
              breed: row.BreedName || '',
              vax: {},
            });
          }
          if (row.VaccineName) grouped.get(row.PetId).vax[row.VaccineName] = row.Status;
        }
        return {
          id: item.PreBookingId,
          ref: item.CaseRef || `PB-${item.PreBookingId}`,
          cid: item.ClientId,
          dir: item.MovementDirection,
          mode: item.TravelMode,
          prefs: item.TravelPreferences || '',
          by: item.CreatedBy,
          created: new Date(item.CreatedAt).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric', timeZone: 'UTC' }),
          route: '',
          month: '',
          stage: stageMap[item.PipelineStage] || item.PipelineStage,
          pets: [...grouped.values()],
        };
      });
      setCatalog(catalogs);
      setPostCatalogs(postCatalogsData);
      setPostCases(mappedPostCases);
      setDashboard(dashboardData);
      setClients(mappedClients);
      setBookings(mapped);
      setLoaded(true);
      return true;
    } catch (error) {
      setLoadError(error instanceof Error ? error.message : 'Unable to load application data.');
      return false;
    } finally {
      setLoading(false);
    }
  }, []);

  const findClient = useCallback((id) => clients.find((client) => client.id === id), [clients]);

  const createBooking = async (draft) => {
    const record = await httpClient.post('/prebookings', {
      client: {
        name: draft.newClient.name,
        phone: draft.newClient.phone,
        email: draft.newClient.email,
        address: [
          draft.newClient.addressLine1,
          draft.newClient.addressLine2,
          draft.newClient.city,
          draft.newClient.region,
          draft.newClient.postalCode,
          draft.newClient.country,
        ].filter(Boolean).join(', '),
      },
      movementDirection: draft.direction,
      travelMode: draft.travelMode,
      travelPreferences: draft.prefs || null,
      pets: draft.pets.map((pet) => ({
        petName: pet.name || '',
        petType: pet.type.toLowerCase(),
        breedId: findBreedId(catalog.breeds, pet),
        vaccines: pet.vaccines.map((vaccine) => ({ name: vaccine.name, status: vaccine.status })),
      })),
    });
    if (!await load()) {
      throw new Error('The Pre-Booking was saved, but updated database records could not be loaded. Please reload the application.');
    }
    return { id: record.preBookingId, ref: record.caseRef || `PB-${record.preBookingId}`, dir: draft.direction };
  };

  const cycleVaccine = async (bookingId, petIndex, vaccineName) => {
    const booking = bookings.find((item) => item.id === bookingId);
    const pet = booking?.pets[petIndex];
    if (!booking || !pet) throw new Error('The selected pet could not be found.');
    const currentStatus = pet.vax[vaccineName];
    const status = nextVaccineStatus[currentStatus];
    if (!status) throw new Error('The current vaccine status is not supported.');

    await httpClient.patch(`/prebookings/${bookingId}/pets/${pet.id}/vaccinations`, { vaccineName, status });
    if (!await load()) {
      throw new Error('The vaccine status was saved, but updated database records could not be loaded. Please reload the application.');
    }
  };

  const savePostCase = async (type, caseItem) => {
    if (type === 'approval') {
      await httpClient.post(`/postbookings/${caseItem.postBookingId}/approve`, {});
    } else if (type === 'payment') {
      await httpClient.post(`/postbookings/${caseItem.postBookingId}/confirm-down-payment`, {});
    } else {
      await httpClient.put(`/postbookings/${caseItem.postBookingId}/modules/${type}`, { caseItem });
    }
    if (!await load()) {
      throw new Error('The change was submitted, but refreshed database records could not be loaded. Please reload the application.');
    }
  };

  return {
    bookings,
    clients,
    postCases,
    postCatalogs,
    dashboard,
    catalog,
    loading,
    loadError,
    loaded,
    load,
    findClient,
    cycleVaccine,
    createBooking,
    savePostCase,
  };
}
